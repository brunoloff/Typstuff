#pragma once

#include <QString>

#include <functional>
#include <map>
#include <vector>

namespace typstuff::text {

// A landmark in a Typst source: a heading, a figure, or a label.
struct OutlineEntry {
    enum class Kind { Heading, Figure, Label };
    Kind kind{Kind::Heading};
    QString path;
    qsizetype position{0}; // UTF-16 offset where the entry's line starts
    int line{0};           // from 1
    int level{1};          // headings: the number of '=', or a #heading call's level
    QString text;
    // A slide made by a call: its title's repeats read "Title (2/3)", each with the first words
    // of its body as its detail.
    bool slide{false};
    QString detail{};
    bool operator==(const OutlineEntry &) const = default;
};

// The headings, figures and labels of one file, in order. Lines inside raw blocks (```) and
// comments are skipped; this is a reading of the source, not of the compiled document.
[[nodiscard]] std::vector<OutlineEntry> outlineOf(const QString &path, const QString &text);
// Slides of one title in a row (an animation's steps written out as slides) read "Title (2/3)"
// and keep the first words of their bodies to tell them apart; a slide of its own keeps neither.
void numberRepeats(std::vector<OutlineEntry> &entries);

// The outline of several files as the document reads: the main file's, each included file's
// entries where its #include is; then the document's other files (isSource) that nothing
// includes, in path order.
[[nodiscard]] std::vector<OutlineEntry>
outlineOf(const std::map<QString, QString> &texts, const QString &mainFile,
          const std::function<bool(const QString &)> &isSource);

// The heading a position falls under, or -1: an index into entries.
[[nodiscard]] int sectionAt(const std::vector<OutlineEntry> &entries, const QString &path,
                            qsizetype position);

} // namespace typstuff::text
