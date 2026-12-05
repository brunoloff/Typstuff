#pragma once

// What a compiled document says about itself, whatever its language (Typst, LaTeX). Positions
// are UTF-16 offsets into a project file; places on a page are in points from its top left.

#include <QString>

#include <cstddef>
#include <optional>
#include <stdexcept>
#include <utility>
#include <vector>

namespace typstuff::document {

// A failure a document engine reported, with its message.
class EngineError : public std::runtime_error {
  public:
    using std::runtime_error::runtime_error;
};

struct Diagnostic {
    bool error{true};
    QString message;
    QString hints;
    QString path; // empty when it points nowhere
    qsizetype start{0};
    qsizetype end{0};
    bool operator==(const Diagnostic &) const = default;
};

// TeX's warning of a box it could not fill or fit (Overfull \hbox, Underfull \vbox, Tight,
// Loose): many in a typical document, hidden unless asked for.
[[nodiscard]] bool isBoxWarning(const Diagnostic &diagnostic);

struct PageInfo {
    double width{0}; // points
    double height{0};
    quint64 hash{0};
};

struct Completion {
    QString label;
    QString apply; // the engine's snippet syntax
    QString detail;
    int kind{0};         // the engine's own kind, for the completion's icon
    bool isLabel{false}; // completes a label (a reference to one)
};

struct Completions {
    qsizetype from{0};
    std::vector<Completion> items;
};

struct SourcePosition {
    QString path;
    qsizetype position{0};
};

// Where a place in a file shows on a page. Not exact when the place itself shows nothing (code)
// and the caret stands at the nearest text.
struct Caret {
    std::size_t page{0};
    double x{0};
    double top{0};
    double height{0};
    bool exact{true};
};

// A rectangle on a page.
struct Area {
    std::size_t page{0};
    double x{0};
    double y{0};
    double width{0};
    double height{0};
};

// Where something is defined: in a project file ("place", path and range), a whole project file
// ("file", path), or the language's standard library ("std", name).
struct Definition {
    QString kind;
    QString path;
    qsizetype start{0};
    qsizetype end{0};
    QString name;
};

// A label of a compiled document: what a reference to it reads ("Table 1"; empty when the
// element has no number) and the element's own text (a figure's caption, a heading's title).
struct LabelReading {
    QString name;
    QString reading;
    QString text;
};

// The source position nearest a point on a page; exact when the point is on the text itself.
struct PagePosition {
    QString path;
    qsizetype position{0};
    bool exact{false};
    bool aside{false}; // not the main text: a header, footer or outline entry, or a template's
};

// An equation in a file: from its opening delimiter to after its closing one.
struct Equation {
    qsizetype start{0};
    qsizetype end{0};
    bool block{false}; // display math
    // Its formula, between its delimiters (Typst's $, LaTeX's \[ or \begin{equation}).
    qsizetype innerStart{0};
    qsizetype innerEnd{0};
};

// One kind of syntax, whatever the language: the engines give theirs as these (PT_TAG_*'s order).
enum class HighlightTag {
    Comment,
    Punctuation,
    Escape,
    Strong,
    Emphasis,
    Link,
    Raw,
    Label,
    Reference,
    Heading,
    ListMarker,
    ListTerm,
    MathDelimiter,
    MathOperator,
    MathGrouping,
    Keyword,
    Operator,
    Number,
    String,
    Function,
    Interpolated,
    Error,
};

// A range of a text in one kind of syntax.
struct Highlight {
    qsizetype start{0};
    qsizetype end{0};
    HighlightTag tag{HighlightTag::Comment};
    bool operator==(const Highlight &) const = default;
};

// A link in a file: all of it, where it goes as written, and its text.
struct Link {
    qsizetype start{0};
    qsizetype end{0};
    qsizetype targetStart{0};
    qsizetype targetEnd{0};
    std::optional<std::pair<qsizetype, qsizetype>> body;
};

} // namespace typstuff::document
