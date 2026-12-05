#include "latex/latex_editing.hpp"
#include "latex/latex_ide.hpp"

#include <gtest/gtest.h>

#include <algorithm>

using namespace typstuff;
using latex::Texts;

namespace {

const QString preamble = QStringLiteral(
    "\\documentclass{article}\n\\newcommand{\\R}{\\mathbb{R}}\n\\newcommand\\pair[2]{(#1,#2)}\n"
    "\\newtheorem{lemma}{Lemma}\n\\begin{document}\n");

// The position just after a needle in a text.
qsizetype after(const QString &text, const QString &needle) {
    const qsizetype at = text.indexOf(needle);
    EXPECT_GE(at, 0) << needle.toStdString();
    return at + needle.size();
}

const document::Completion *item(const document::Completions &found, const QString &label) {
    const auto it =
        std::find_if(found.items.begin(), found.items.end(),
                     [&label](const document::Completion &c) { return c.label == label; });
    return it == found.items.end() ? nullptr : &*it;
}

} // namespace

TEST(LatexIde, ReadsWhatIsAtAPosition) {
    const QString text = QStringLiteral("ü $\\al$ \\ref{a,b");
    const latex::Context math = latex::contextAt(text, after(text, "\\al"));
    EXPECT_EQ(math.mode, latex::Context::Mode::Math);
    EXPECT_EQ(math.command, QStringLiteral("\\al"));
    EXPECT_EQ(math.commandStart, 3);
    const latex::Context reference = latex::contextAt(text, text.size());
    ASSERT_TRUE(reference.argument);
    EXPECT_EQ(reference.argument->role, QStringLiteral("reference"));
    EXPECT_EQ(
        latex::keyAround(text, reference.argument->start, reference.argument->end, text.size()),
        std::pair(text.size() - 1, text.size()));
}

TEST(LatexIde, CompletesCommandsWithThoseTheProjectDefines) {
    const QString text = preamble + QStringLiteral("See \\pa and $\\fr$");
    const Texts texts{{QStringLiteral("main.tex"), text}};
    const document::Completions prose =
        latex::complete(texts, QStringLiteral("main.tex"), after(text, "See \\pa"));
    EXPECT_EQ(prose.from, text.indexOf(QStringLiteral("\\pa and")));
    ASSERT_NE(item(prose, QStringLiteral("\\pair")), nullptr);
    EXPECT_EQ(item(prose, QStringLiteral("\\pair"))->apply, QStringLiteral("\\pair{${}}{${}}"));
    EXPECT_NE(item(prose, QStringLiteral("\\section")), nullptr);
    EXPECT_EQ(item(prose, QStringLiteral("\\frac")), nullptr) << "math's only in math";
    const document::Completions math =
        latex::complete(texts, QStringLiteral("main.tex"), after(text, "\\fr"));
    EXPECT_NE(item(math, QStringLiteral("\\frac")), nullptr);
    EXPECT_TRUE(latex::complete(texts, QStringLiteral("main.tex"), 0).items.empty());
}

TEST(LatexIde, PairsABeginWithItsEnd) {
    const QString text = preamble + QStringLiteral("  \\begin{}\n\\begin{ite");
    const Texts texts{{QStringLiteral("main.tex"), text}};
    const qsizetype braces = after(text, "  \\begin{");
    const document::Completions closed = latex::complete(texts, QStringLiteral("main.tex"), braces);
    EXPECT_EQ(closed.from, braces);
    ASSERT_NE(item(closed, QStringLiteral("itemize")), nullptr);
    EXPECT_EQ(item(closed, QStringLiteral("itemize"))->apply,
              QStringLiteral("itemize}\n    \\item ${}\n  \\end{itemize"))
        << "the closing brace there closes \\end";
    ASSERT_NE(item(closed, QStringLiteral("lemma")), nullptr) << "the project's theorem";
    const document::Completions open =
        latex::complete(texts, QStringLiteral("main.tex"), text.size());
    EXPECT_TRUE(
        item(open, QStringLiteral("itemize"))->apply.endsWith(QStringLiteral("\\end{itemize}")));
}

TEST(LatexIde, CompletesLabelsKeysAndFiles) {
    const QString text = preamble + QStringLiteral("\\section{A}\\label{sec:a} \\ref{} "
                                                   "\\cite{x,} \\input{}");
    const Texts texts{{QStringLiteral("main.tex"), text},
                      {QStringLiteral("refs.bib"), QStringLiteral("@book{knuth84, title={TeX}}")},
                      {QStringLiteral("ch/one.tex"), QStringLiteral("\\label{one}")}};
    const auto at = [&](const char *needle) {
        return latex::complete(texts, QStringLiteral("main.tex"), after(text, needle));
    };
    const document::Completions labels = at("\\ref{");
    EXPECT_NE(item(labels, QStringLiteral("sec:a")), nullptr);
    ASSERT_NE(item(labels, QStringLiteral("one")), nullptr);
    EXPECT_TRUE(item(labels, QStringLiteral("one"))->isLabel);
    const document::Completions keys = at("\\cite{x,");
    EXPECT_EQ(keys.from, after(text, "\\cite{x,"));
    ASSERT_NE(item(keys, QStringLiteral("knuth84")), nullptr);
    EXPECT_NE(item(at("\\input{"), QStringLiteral("ch/one")), nullptr);
}

TEST(LatexIde, GoesToDefinitions) {
    const QString text = preamble + QStringLiteral("$\\R$ \\ref{one} \\cite{knuth84} "
                                                   "\\input{ch/one} \\begin{lemma}");
    const Texts texts{{QStringLiteral("main.tex"), text},
                      {QStringLiteral("refs.bib"), QStringLiteral("@book{knuth84, title={TeX}}")},
                      {QStringLiteral("ch/one.tex"), QStringLiteral("x \\label{one}")}};
    const auto at = [&](const char *needle) {
        return latex::definition(texts, QStringLiteral("main.tex"), after(text, needle) - 1);
    };
    const auto command = at("$\\R");
    ASSERT_TRUE(command);
    EXPECT_EQ(command->start, text.indexOf(QStringLiteral("\\R}")));
    const auto label = at("\\ref{one");
    ASSERT_TRUE(label);
    EXPECT_EQ(std::pair(label->path, label->start), std::pair(QStringLiteral("ch/one.tex"), 9));
    const auto entry = at("\\cite{knuth84");
    ASSERT_TRUE(entry);
    EXPECT_EQ(std::pair(entry->path, entry->start), std::pair(QStringLiteral("refs.bib"), 6));
    const auto file = at("\\input{ch/one");
    ASSERT_TRUE(file);
    EXPECT_EQ(std::pair(file->kind, file->path),
              std::pair(QStringLiteral("file"), QStringLiteral("ch/one.tex")));
    EXPECT_TRUE(at("\\begin{lemma"));
    EXPECT_FALSE(latex::definition(texts, QStringLiteral("main.tex"), 2)) << "not a name";
}

TEST(LatexIde, ReadsWhatLabelsMark) {
    const QString text =
        preamble + QStringLiteral("\\section{Results}\\label{sec:r}\n"
                                  "\\begin{figure}\\caption{Gaps}\\label{fig:g}\\end{figure}\n"
                                  "\\begin{equation}x\\label{eq:x}\\end{equation}\n"
                                  "\\begin{lemma}\\label{lem:a}\\end{lemma}");
    const auto readings =
        latex::labelReadings({{QStringLiteral("main.tex"), text}}, QStringLiteral("main.tex"));
    ASSERT_EQ(readings.size(), 4U);
    EXPECT_EQ(std::pair(readings[0].reading, readings[0].text),
              std::pair(QStringLiteral("Section"), QStringLiteral("Results")));
    EXPECT_EQ(std::pair(readings[1].reading, readings[1].text),
              std::pair(QStringLiteral("Figure"), QStringLiteral("Gaps")));
    EXPECT_EQ(readings[2].reading, QStringLiteral("Equation"));
    EXPECT_EQ(readings[3].reading, QStringLiteral("Lemma"));
}
