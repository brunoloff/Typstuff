#include "text/ai_calls.hpp"

#include <gtest/gtest.h>

using namespace typstuff::text;

TEST(LatexAiCalls, FindsQuestionsAndConversations) {
    const QString text = QStringLiteral(
        "A \\ai{ask {this} here} b \\ai{q}\n  {the \\textbf{answer}} c\n\n{not a part}\n"
        "\\aiconversation{Why?}{Because.} % \\ai{in a comment}\n\\aid{no} \\ai{unclosed");
    const std::vector<AiCall> calls = latexAiCalls(text);
    ASSERT_EQ(calls.size(), 3U);
    EXPECT_EQ(calls[0].kind, AiCall::Kind::Question);
    EXPECT_EQ(calls[0].parts, QStringList{QStringLiteral("ask {this} here")});
    EXPECT_EQ(text.mid(calls[0].start, calls[0].end - calls[0].start),
              QStringLiteral("\\ai{ask {this} here}"));
    EXPECT_EQ(calls[1].parts,
              (QStringList{QStringLiteral("q"), QStringLiteral("the \\textbf{answer}")}))
        << "a part after a line break; none after a blank line";
    EXPECT_EQ(calls[2].kind, AiCall::Kind::Conversation);
    EXPECT_EQ(calls[2].parts.size(), 2);
    EXPECT_TRUE(
        latexAiCalls(QStringLiteral("\\newcommand\\ai{\\x}\\renewcommand{\\aiconversation}{y}"))
            .empty())
        << "typstuff.sty's definitions are no requests";
}

TEST(LatexAiCalls, WritesCallsBackSafely) {
    EXPECT_EQ(latexAiCallText(AiCall::Kind::Question, {QStringLiteral("x"), QStringLiteral("y")}),
              QStringLiteral("\\ai{x}{y}"));
    EXPECT_EQ(latexAiCallText(AiCall::Kind::Conversation, {}),
              QStringLiteral("\\aiconversation{}"));
    EXPECT_EQ(latexAiPartText(QStringLiteral("a \\emph{b} c")), QStringLiteral("a \\emph{b} c"));
    EXPECT_EQ(latexAiPartText(QStringLiteral("a} {b")), QStringLiteral("a\\} \\{b"));
    EXPECT_EQ(latexAiPartText(QStringLiteral("kept \\} escaped")),
              QStringLiteral("kept \\} escaped"));
    const QString call =
        latexAiCallText(AiCall::Kind::Question, {latexAiPartText(QStringLiteral("x}y{z\\"))});
    const std::vector<AiCall> read = latexAiCalls(call + QStringLiteral(" after"));
    ASSERT_EQ(read.size(), 1U);
    EXPECT_EQ(read.front().end, call.size());
}
