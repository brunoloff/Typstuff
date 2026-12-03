#pragma once

#include <QString>

#include <vector>

namespace typstuff::text {

// What changed between two texts (before an edit and after), as one stretch: what is left
// between their common start and end. [start, beforeEnd) in `before` became
// [start, afterEnd) in `after`.
struct Stretch {
    qsizetype start{0};
    qsizetype beforeEnd{0};
    qsizetype afterEnd{0};
    bool operator==(const Stretch &) const = default;
};
[[nodiscard]] Stretch changedStretch(const QString &before, const QString &after);

// Where a position in `after` is in `before`: unchanged before the edit, moved by its length
// after it, and at the end of the old stretch within it (so a caret drawn from pages compiled
// before the latest typing stays at the end of what they show).
[[nodiscard]] qsizetype positionBefore(const QString &before, const QString &after,
                                       qsizetype position);

// The other way: where a position in `before` (found on pages compiled from it) is in `after`.
// Within the old stretch, the end of the new one.
[[nodiscard]] qsizetype positionAfter(const QString &before, const QString &after,
                                      qsizetype position);

// Text inserted into a copy of a text: at a position of the real text, so many characters
// (before that position's character), in order. The pages of a document that does not compile
// are of such a copy, its errors shown as code.
struct Inserted {
    qsizetype at{0};
    qsizetype length{0};
    bool operator==(const Inserted &) const = default;
};
// A position of the real text in the copy (after what was inserted at it).
[[nodiscard]] qsizetype inCopy(const std::vector<Inserted> &inserted, qsizetype position);
// A position of the copy in the real text; in inserted text, where it was inserted.
[[nodiscard]] qsizetype inReal(const std::vector<Inserted> &inserted, qsizetype position);
// The real text again, from the copy.
[[nodiscard]] QString withoutInsertions(const QString &copy, const std::vector<Inserted> &inserted);

} // namespace typstuff::text
