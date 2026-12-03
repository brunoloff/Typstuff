#pragma once

#include <QString>

#include <optional>

namespace typstuff::text {

// A function defined in a Typst text (`let name(params) = body`): its name, and where the
// definition starts (at `let`) and its body ends (UTF-16 positions).
struct FunctionDefinition {
    QString name;
    qsizetype start{0};
    qsizetype end{0};
    bool operator==(const FunctionDefinition &) const = default;
};

// The function whose definition holds a position (the innermost of nested ones); none for a
// position outside every function (the document's own text, a variable's value).
[[nodiscard]] std::optional<FunctionDefinition> functionAround(const QString &text,
                                                               qsizetype position);

// Where a call in [from, to) starts (at its `#` in markup): of the function `name` if there is
// one, else of any function; the first of them, or the last when fromEnd. None when the range
// has no call.
[[nodiscard]] std::optional<qsizetype> callIn(const QString &text, const QString &name,
                                              qsizetype from, qsizetype to, bool fromEnd);

} // namespace typstuff::text
