#include "language/language.hpp"

#include <QFile>

#include <gtest/gtest.h>

using namespace typstuff;

namespace {

const language::Language &latex() { return language::latexLanguage(); }

QString corpusText(const QString &path) {
    QFile file(QStringLiteral(TYPSTUFF_LATEX_CORPUS "/") + path);
    return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()) : QString();
}

// The headings of entries, "level text".
QStringList headings(const std::vector<text::OutlineEntry> &entries) {
    QStringList out;
    for (const text::OutlineEntry &e : entries)
        if (e.kind == text::OutlineEntry::Kind::Heading)
            out << QStringLiteral("%1 %2").arg(e.level).arg(e.text);
    return out;
}

} // namespace

TEST(LatexLanguage, ColoursFromTheSyntaxTree) {
    const QString text = QStringLiteral("% ü\n\\section{Tïtle} $x$");
    const std::vector<document::Highlight> colours = latex().highlight(text);
    ASSERT_FALSE(colours.empty());
    EXPECT_EQ(colours.front(), (document::Highlight{0, 3, document::HighlightTag::Comment}));
    const auto heading = std::find_if(colours.begin(), colours.end(), [](const auto &h) {
        return h.tag == document::HighlightTag::Heading;
    });
    ASSERT_NE(heading, colours.end());
    EXPECT_EQ(text.mid(heading->start, heading->end - heading->start), QStringLiteral("Tïtle"));
}

TEST(LatexLanguage, OutlinesAFileRankedFromItsHighestHeading) {
    const QString text = QStringLiteral("\\section{One}\\label{sec:one}\n\\subsection{Two}"
                                        "\n\\begin{figure}\\caption{Cat}\\end{figure}");
    const auto entries = latex().outline(QStringLiteral("a.tex"), text);
    EXPECT_EQ(headings(entries), (QStringList{QStringLiteral("1 One"), QStringLiteral("2 Two")}));
    ASSERT_EQ(entries.size(), 4U);
    EXPECT_EQ(entries[1].kind, text::OutlineEntry::Kind::Label);
    EXPECT_EQ(entries[1].text, QStringLiteral("sec:one"));
    EXPECT_EQ(entries[2].line, 2);
    EXPECT_EQ(entries[2].position, text.indexOf(QStringLiteral("\\subsection")));
    EXPECT_EQ(entries[3].kind, text::OutlineEntry::Kind::Figure);
    EXPECT_EQ(entries[3].path, QStringLiteral("a.tex"));
}

TEST(LatexLanguage, OutlinesTheThesisAcrossItsIncludes) {
    std::map<QString, QString> texts;
    for (const QString &path :
         {QStringLiteral("main.tex"), QStringLiteral("frontmatter.tex"),
          QStringLiteral("chapters/introduction.tex"), QStringLiteral("chapters/results.tex")})
        texts[path] = corpusText(QStringLiteral("thesis/") + path);
    ASSERT_FALSE(texts[QStringLiteral("main.tex")].isEmpty());
    texts[QStringLiteral("notes.tex")] = QStringLiteral("\\section{Loose notes}");
    const auto entries = latex().documentOutline(texts, QStringLiteral("main.tex"));
    EXPECT_EQ(headings(entries),
              (QStringList{QStringLiteral("1 Abstract"), QStringLiteral("1 Acknowledgements"),
                           QStringLiteral("1 Introduction"), QStringLiteral("2 Questions"),
                           QStringLiteral("3 Scope"), QStringLiteral("1 Results"),
                           QStringLiteral("2 Sizes"), QStringLiteral("1 Data"),
                           QStringLiteral("2 Loose notes")}));
    EXPECT_EQ(entries.front().path, QStringLiteral("frontmatter.tex"));
}

TEST(LatexLanguage, ReadsProseAndTheDocumentsLanguage) {
    const QString text = QStringLiteral("\\usepackage[ngerman]{babel}\\label{x}Wörter hier");
    const auto prose = latex().prose(text);
    ASSERT_EQ(prose.size(), 2U);
    EXPECT_EQ(text.mid(prose[0].first, prose[0].second - prose[0].first), QStringLiteral("Wörter"));
    EXPECT_EQ(latex().writtenIn(text), QStringLiteral("de"));
    EXPECT_TRUE(latex().writtenIn(QStringLiteral("\\documentclass{article}")).isEmpty());
}

TEST(LatexLanguage, FindsAndRenamesLabels) {
    const QString text = QStringLiteral("\\label{sec:a} see \\cref{sec:a,sec:b} and \\cite{sec:a}");
    const std::vector<language::LabelUse> uses = latex().labelUses(text, QStringLiteral("sec:a"));
    ASSERT_EQ(uses.size(), 2U);
    EXPECT_EQ(uses[0], (language::LabelUse{0, true}));
    EXPECT_EQ(uses[1], (language::LabelUse{text.indexOf(QStringLiteral("\\cref")), false}));
    QString renamed = text;
    const auto edits = latex().labelRenames(text, QStringLiteral("sec:a"), QStringLiteral("intro"));
    ASSERT_EQ(edits.size(), 2U);
    for (auto it = edits.rbegin(); it != edits.rend(); ++it)
        renamed.replace(it->start, it->end - it->start, it->text);
    EXPECT_EQ(renamed, QStringLiteral("\\label{intro} see \\cref{intro,sec:b} and \\cite{sec:a}"));
    EXPECT_TRUE(latex().labelRenames(text, QStringLiteral("sec:a"), QStringLiteral("a b")).empty());
}

TEST(LatexLanguage, PlacesAMissingDollarAtTheDollarLeftOpen) {
    const QString text = QStringLiteral("A price of $5 here.\n\nNext paragraph $x$.\n");
    const std::map<QString, QString> texts{{QStringLiteral("main.tex"), text}};
    const document::Diagnostic missing{true,
                                       QStringLiteral("Missing $ inserted"),
                                       QStringLiteral("TeX's help"),
                                       QStringLiteral("main.tex"),
                                       text.indexOf(QStringLiteral("\n\n")),
                                       text.indexOf(QStringLiteral("\n\n")) + 1};
    const auto out = latex().explained({missing}, texts);
    ASSERT_EQ(out.size(), 1U);
    EXPECT_EQ(out[0].start, text.indexOf(QLatin1Char('$')));
    EXPECT_EQ(out[0].end, out[0].start + 1);
    EXPECT_TRUE(out[0].hints.startsWith(QStringLiteral("This $ opens math")));
    EXPECT_TRUE(out[0].hints.endsWith(QStringLiteral("TeX's help")));
    document::Diagnostic other = missing;
    other.message = QStringLiteral("Undefined control sequence");
    EXPECT_EQ(latex().explained({other}, texts)[0], other) << "others as they are";
    const std::map<QString, QString> closed{{QStringLiteral("main.tex"), QStringLiteral("$x$ ^")}};
    EXPECT_EQ(latex().explained({missing}, closed)[0].start, missing.start)
        << "no $ left open: where TeX said";
}
