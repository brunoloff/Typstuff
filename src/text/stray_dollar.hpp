#pragma once

#include <QString>

#include <optional>

namespace typstuff::text {

// For Typst's "unclosed delimiter" on a `$` at `reported`: the `$` that more likely went
// unclosed. A stray `$` pairs with the next formula's opening `$`, so the math runs on from it
// (over paragraphs) and Typst finds the last `$` unclosed, far from the slip. The first paragraph
// before the reported one with an odd number of `$` (escaped ones, raw text and comments left
// out) holds it: its last `$`. nullopt when no paragraph before is odd (the reported `$` is it).
[[nodiscard]] std::optional<qsizetype> strayDollar(const QString &text, qsizetype reported);

} // namespace typstuff::text
