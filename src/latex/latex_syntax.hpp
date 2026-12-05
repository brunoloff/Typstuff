#pragma once

// LaTeX's syntax as the engine reads it (engine/src/latex_syntax, pt_latex_*): colours, the
// outline, labels, prose and the document's language. Positions are UTF-16.

#include "document/document_types.hpp"

#include <QString>

#include <utility>
#include <vector>

namespace typstuff::latex {

[[nodiscard]] std::vector<document::Highlight> highlight(const QString &text);

// An outline entry as the syntax gives it.
struct SyntaxEntry {
    enum class Kind { Heading, Figure, Label, Include };
    Kind kind{Kind::Heading};
    qsizetype position{0}; // where its line starts
    int line{0};           // from 1
    int level{0};          // headings: \part 1 ... \subparagraph 7, a beamer frame 8
    QString text;          // a heading's or caption's words, a label's or an included file's name
    bool slide{false};     // a beamer frame
    QString detail;        // a frame's first words, telling frames of one title apart
    bool operator==(const SyntaxEntry &) const = default;
};
[[nodiscard]] std::vector<SyntaxEntry> outline(const QString &text);

// A label named in a text: the name's range, where the command naming it starts, and whether it
// is the label's definition (\label) or a reference.
struct LabelName {
    QString name;
    qsizetype start{0};
    qsizetype end{0};
    qsizetype command{0};
    bool definition{false};
    bool operator==(const LabelName &) const = default;
};
[[nodiscard]] std::vector<LabelName> labels(const QString &text);

[[nodiscard]] std::vector<std::pair<qsizetype, qsizetype>> prose(const QString &text);

// The dictionary the document asks for ("de", "en_GB"); empty when it does not say.
[[nodiscard]] QString documentLanguage(const QString &text);

} // namespace typstuff::latex
