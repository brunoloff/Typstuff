#pragma once

#include <QString>
#include <QStringList>

#include <vector>

namespace typstuff::text {

// An AI request written in a text (docs/ai.md): a question and its thread, `#ai[question]` or
// `#ai([question], [answer], [follow-up], …)`, shown as a badge; or a conversation typeset on the
// page, `#ai-conversation(…)` with the same parts.
struct AiCall {
    enum class Kind { Question, Conversation };
    Kind kind{Kind::Question};
    qsizetype start{0}; // the `#`
    qsizetype end{0};   // after the closing bracket
    QStringList parts;  // the content blocks' insides, in order
    bool operator==(const AiCall &) const = default;
};

// The AI calls in a text, in order. A call whose brackets do not close is left out.
[[nodiscard]] std::vector<AiCall> aiCalls(const QString &text);

// Text typed for a part, made safe between its brackets: a `[` or `]` without its pair, and a
// `\` at the end, are escaped (`\[`, `\]`, `\\`), so that the call still closes where it should.
[[nodiscard]] QString aiPartText(const QString &text);

// A call as written: `#ai[prompt]` for one part, `#ai([a], [b])` for more.
[[nodiscard]] QString aiCallText(AiCall::Kind kind, const QStringList &parts);

// LaTeX's (latex_ai_calls.cpp, typstuff.sty's macros): `\ai{question}{answer}…` and
// `\aiconversation{…}…`, start at the backslash; a part's braces without their pair escaped
// (`\{`, `\}`); a call as written, a group per part.
[[nodiscard]] std::vector<AiCall> latexAiCalls(const QString &text);
[[nodiscard]] QString latexAiPartText(const QString &text);
[[nodiscard]] QString latexAiCallText(AiCall::Kind kind, const QStringList &parts);

} // namespace typstuff::text
