#include "text/drawings.hpp"

#include <gtest/gtest.h>

using namespace typstuff::text;

namespace {

const QString figures = QStringLiteral(
    "#let size = 3\n"
    "#let squares(n, label: \"(row)\") = {\n"
    "  // a comment with a ) in it\n"
    "  for i in range(n) [Row #i #text(red)[\\]] ]\n"
    "}\n"
    "#let pair(a) = box[#a and #a]\n"
    "Plain text after.\n");

qsizetype at(const QString &text, const char *what) { return text.indexOf(QLatin1String(what)); }

} // namespace

TEST(Drawings, FindsTheFunctionThatHoldsAPosition) {
    const auto squares = functionAround(figures, at(figures, "Row"));
    ASSERT_TRUE(squares.has_value());
    EXPECT_EQ(squares->name, QStringLiteral("squares"));
    EXPECT_EQ(squares->start, at(figures, "let squares"));
    EXPECT_EQ(squares->end, at(figures, "}\n#let pair") + 1);
    const auto pair = functionAround(figures, at(figures, "and"));
    ASSERT_TRUE(pair.has_value());
    EXPECT_EQ(pair->name, QStringLiteral("pair"));
}

TEST(Drawings, NoFunctionAroundTopLevelTextOrAVariable) {
    EXPECT_FALSE(functionAround(figures, at(figures, "Plain text")).has_value());
    EXPECT_FALSE(functionAround(figures, at(figures, "3\n")).has_value());
    EXPECT_FALSE(functionAround(QString(), 0).has_value());
    // A definition never finished holds what follows, without reading past the text.
    const QString open = QStringLiteral("#let f(x) = [unclosed text");
    EXPECT_EQ(functionAround(open, open.size() - 2)->end, open.size());
}

TEST(Drawings, TheInnermostOfNestedFunctions) {
    const QString text = QStringLiteral("#let outer(x) = {\n  let inner(y) = [Deep #y]\n  inner(x)\n}\n");
    EXPECT_EQ(functionAround(text, at(text, "Deep"))->name, QStringLiteral("inner"));
    EXPECT_EQ(functionAround(text, at(text, "inner(x)"))->name, QStringLiteral("outer"));
}

TEST(Drawings, FindsTheCallOfAFunctionInARange) {
    const QString main = QStringLiteral(
        "#import \"figures.typ\": squares\n= Title\n\nBefore.\n\n#align(center)[#squares(3)]\n\nAfter.\n#squares(2)\n");
    const qsizetype before = at(main, "Before."), after = at(main, "After.");
    EXPECT_EQ(callIn(main, QStringLiteral("squares"), before, after, false), at(main, "#squares(3)"));
    EXPECT_EQ(callIn(main, QStringLiteral("squares"), 0, after, true), at(main, "#squares(3)"));
    // A name not called there: the first call of any function.
    EXPECT_EQ(callIn(main, QStringLiteral("circles"), before, after, false), at(main, "#align"));
    // No call in the range, or an empty one.
    EXPECT_FALSE(callIn(main, QStringLiteral("squares"), 0, before, false).has_value());
    EXPECT_FALSE(callIn(main, QStringLiteral("squares"), after, after, false).has_value());
    EXPECT_FALSE(callIn(main, QString(), -5, 2, false).has_value());
}
