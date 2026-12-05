#include "language/language.hpp"

#include <gtest/gtest.h>

using namespace typstuff;
using language::languageFor;

namespace {

document::Diagnostic error(const QString &path, qsizetype start, const QString &message) {
    return {true, message, {}, path, start, start + 1};
}

} // namespace

TEST(Languages, ComeFromTheFilesName) {
    EXPECT_EQ(languageFor(QStringLiteral("main.typ")).id(), QStringLiteral("typst"));
    EXPECT_EQ(languageFor(QStringLiteral("ch/one.typ")).id(), QStringLiteral("typst"));
    EXPECT_EQ(languageFor(QStringLiteral("refs.bib")).id(), QStringLiteral("plain"));
    EXPECT_EQ(languageFor(QStringLiteral("typ")).id(), QStringLiteral("plain"));
    EXPECT_EQ(&languageFor(QStringLiteral("a.typ")), &language::typstLanguage());
    EXPECT_EQ(&languageFor(QStringLiteral("a.txt")), &language::plainLanguage());
}

TEST(Languages, TypstHasEveryFeatureAndPlainNone) {
    const language::Features typst = language::typstLanguage().features();
    EXPECT_TRUE(typst.formatBar && typst.cards && typst.slides && typst.pageTyping &&
                typst.labels && typst.sectionMoves);
    EXPECT_EQ(language::plainLanguage().features(), language::Features{});
}

TEST(Languages, TypstIsEditedAsBefore) {
    const language::Language &typst = language::typstLanguage();
    EXPECT_EQ(typst.extension(), QStringLiteral("typ"));
    EXPECT_EQ(typst.commentMarker(), QStringLiteral("//"));
    EXPECT_EQ(typst.bracketPairs(), QStringLiteral("()[]{}\"\"$$"));
    EXPECT_EQ(typst.completionTriggers(), QStringLiteral("#@"));
    EXPECT_TRUE(typst.incremental());
    EXPECT_EQ(typst.usualMainFile(), QStringLiteral("main.typ"));
    EXPECT_TRUE(typst.canBeMain({}));
}

TEST(Languages, PlainFilesAreReadAsBeforeButAreNoDocument) {
    const language::Language &plain = language::plainLanguage();
    EXPECT_TRUE(plain.extension().isEmpty());
    EXPECT_EQ(plain.commentMarker(), QStringLiteral("//"));
    EXPECT_FALSE(plain.incremental());
    EXPECT_TRUE(plain.usualMainFile().isEmpty());
    EXPECT_FALSE(plain.canBeMain(QStringLiteral("= A heading")));
    const auto plainColours = plain.highlight(QStringLiteral("= A"));
    const auto typstColours = language::typstLanguage().highlight(QStringLiteral("= A"));
    ASSERT_EQ(plainColours.size(), typstColours.size());
    for (std::size_t i = 0; i < plainColours.size(); ++i)
        EXPECT_EQ(plainColours[i].tag, typstColours[i].tag);
}

TEST(Languages, TypstReadsItsText) {
    const language::Language &typst = language::typstLanguage();
    const QString text = QStringLiteral("#set text(lang: \"de\")\n= Intro <intro>\nSee @intro.\n");
    EXPECT_FALSE(typst.highlight(text).empty());
    const auto outline = typst.outline(QStringLiteral("main.typ"), text);
    ASSERT_FALSE(outline.empty());
    EXPECT_EQ(outline.front().text, QStringLiteral("Intro"));
    EXPECT_FALSE(typst.prose(text).empty());
    EXPECT_EQ(typst.writtenIn(text), QStringLiteral("de"));
    EXPECT_TRUE(typst.writtenIn(QStringLiteral("Hello")).isEmpty());
}

TEST(Languages, TypstFindsItsLabels) {
    const language::Language &typst = language::typstLanguage();
    const QString text = QStringLiteral("= Intro <intro>\nSee @intro and a@intro.\n");
    EXPECT_TRUE(typst.isLabelName(QStringLiteral("eq:one")));
    EXPECT_FALSE(typst.isLabelName(QStringLiteral("two words")));
    const std::vector<language::LabelUse> uses = typst.labelUses(text, QStringLiteral("intro"));
    ASSERT_EQ(uses.size(), 2U); // not the address
    EXPECT_EQ(uses[0], (language::LabelUse{text.indexOf(QLatin1Char('<')), true}));
    EXPECT_EQ(uses[1], (language::LabelUse{text.indexOf(QLatin1Char('@')), false}));
    EXPECT_EQ(typst.labelRenames(text, QStringLiteral("intro"), QStringLiteral("start")).size(),
              2U);
}

TEST(Languages, TypstFindsAiRequestsOnlyWhereThereAreSome) {
    const language::Language &typst = language::typstLanguage();
    EXPECT_EQ(typst.aiCalls(QStringLiteral("Text #ai[Shorten this]")).size(), 1U);
    EXPECT_TRUE(typst.aiCalls(QStringLiteral("No request")).empty());
}

TEST(Languages, TypstOutlinesTheDocumentAcrossItsFiles) {
    const std::map<QString, QString> texts{
        {QStringLiteral("main.typ"), QStringLiteral("= One\n#include \"two.typ\"\n")},
        {QStringLiteral("two.typ"), QStringLiteral("= Two\n")},
        {QStringLiteral("notes.md"), QStringLiteral("= Not Typst\n")}};
    const auto entries =
        language::typstLanguage().documentOutline(texts, QStringLiteral("main.typ"));
    ASSERT_EQ(entries.size(), 2U);
    EXPECT_EQ(entries[0].text, QStringLiteral("One"));
    EXPECT_EQ(entries[1].text, QStringLiteral("Two"));
}

TEST(Languages, TypstDropsTheErrorsAnUnclosedDelimiterCaused) {
    const std::map<QString, QString> texts{
        {QStringLiteral("main.typ"), QStringLiteral("#f(\na\nb")}};
    const auto shown = language::typstLanguage().explained(
        {error(QStringLiteral("main.typ"), 2, QStringLiteral("unclosed delimiter")),
         error(QStringLiteral("main.typ"), 5, QStringLiteral("expected expression"))},
        texts);
    ASSERT_EQ(shown.size(), 1U);
    EXPECT_EQ(shown[0].start, 2);
}

TEST(Languages, TypstMovesAnUnclosedDollarToTheStrayOne) {
    const QString text = QStringLiteral("A $ stray.\n\nThen $x$ here.\n");
    const std::map<QString, QString> texts{{QStringLiteral("main.typ"), text}};
    const qsizetype reported = text.lastIndexOf(QLatin1Char('$'));
    const auto shown = language::typstLanguage().explained(
        {error(QStringLiteral("main.typ"), reported, QStringLiteral("unclosed delimiter"))}, texts);
    ASSERT_EQ(shown.size(), 1U);
    EXPECT_EQ(shown[0].start, text.indexOf(QLatin1Char('$')));
    EXPECT_TRUE(shown[0].hints.contains(QStringLiteral("line 3")));
}

TEST(Languages, TypstSaysWhereAnUnknownNameIsDefined) {
    const std::map<QString, QString> texts{
        {QStringLiteral("main.typ"), QStringLiteral("#helper()")},
        {QStringLiteral("lib.typ"), QStringLiteral("#let helper() = 1")}};
    const auto shown = language::typstLanguage().explained(
        {error(QStringLiteral("main.typ"), 1, QStringLiteral("unknown variable: helper"))}, texts);
    ASSERT_EQ(shown.size(), 1U);
    EXPECT_TRUE(shown[0].hints.contains(QStringLiteral("lib.typ")));
}

TEST(Languages, LaTeXFilesAreLaTeX) {
    EXPECT_EQ(languageFor(QStringLiteral("main.tex")).id(), QStringLiteral("latex"));
    EXPECT_EQ(&languageFor(QStringLiteral("mystyle.sty")), &language::latexLanguage());
    EXPECT_EQ(&languageFor(QStringLiteral("thesis.cls")), &language::latexLanguage());
    EXPECT_EQ(&languageFor(QStringLiteral("refs.bib")), &language::plainLanguage());
}

TEST(Languages, LaTeXHasItsMarks) {
    const language::Language &latex = language::latexLanguage();
    EXPECT_EQ(latex.extension(), QStringLiteral("tex"));
    EXPECT_EQ(latex.commentMarker(), QStringLiteral("%"));
    EXPECT_EQ(latex.bracketPairs(), QStringLiteral("{}[]$$\\(\\)\\[\\]"));
    EXPECT_EQ(latex.completionTriggers(), QStringLiteral("\\{,"));
    EXPECT_EQ(latex.features(), (language::Features{.formatBar = true,
                                                    .cards = true,
                                                    .slides = true,
                                                    .pageTyping = true,
                                                    .labels = true,
                                                    .sectionMoves = true}));
    EXPECT_FALSE(latex.incremental());
    ASSERT_EQ(latex.aiCalls(QStringLiteral("\\ai{x}")).size(), 1U);
    EXPECT_EQ(latex.aiCallText(text::AiCall::Kind::Question, {QStringLiteral("x")}),
              QStringLiteral("\\ai{x}"));
}

TEST(Languages, ALaTeXMainFileHasADocumentClass) {
    const language::Language &latex = language::latexLanguage();
    EXPECT_EQ(latex.usualMainFile(), QStringLiteral("main.tex"));
    EXPECT_TRUE(latex.canBeMain(QStringLiteral("\\documentclass{article}")));
    EXPECT_TRUE(
        latex.canBeMain(QStringLiteral("% !TEX program = xelatex\n  \\documentclass{book}")));
    EXPECT_FALSE(latex.canBeMain(QStringLiteral("% \\documentclass{article}")));
    EXPECT_FALSE(latex.canBeMain(QStringLiteral("\\chapter{One}")));
}

TEST(Languages, LaTeXLabelsTakeMostCharacters) {
    const language::Language &latex = language::latexLanguage();
    EXPECT_TRUE(latex.isLabelName(QStringLiteral("fig:a-b_c.1")));
    EXPECT_FALSE(latex.isLabelName(QStringLiteral("two words")));
    EXPECT_FALSE(latex.isLabelName(QStringLiteral("a}b")));
    EXPECT_FALSE(latex.isLabelName({}));
}

TEST(Languages, LaTeXShowsTheEnginesDiagnosticsAsTheyAre) {
    const std::vector<document::Diagnostic> all{
        error(QStringLiteral("main.tex"), 3, QStringLiteral("Undefined control sequence"))};
    EXPECT_EQ(language::latexLanguage().explained(all, {}), all);
}
