#pragma once

#include <QString>
#include <QStringList>

#include <vector>

namespace peertype::text {

// An AI request written in a text (docs/ai.md): `#ai[prompt]`, `#ai([prompt], [proposal])`, or
// `#ai-question([question], [answer], [follow-up], …)`.
struct AiCall {
    enum class Kind { Fill, Question };
    Kind kind{Kind::Fill};
    qsizetype start{0}; // the `#`
    qsizetype end{0};   // after the closing bracket
    QStringList parts;  // the content blocks' insides, in order
    bool operator==(const AiCall &) const = default;
};

// The AI calls in a text, in order. A call whose brackets do not close is left out.
[[nodiscard]] std::vector<AiCall> aiCalls(const QString &text);

// A call as written: `#ai[prompt]` for one part, `#ai([a], [b])` for more.
[[nodiscard]] QString aiCallText(AiCall::Kind kind, const QStringList &parts);

} // namespace peertype::text
