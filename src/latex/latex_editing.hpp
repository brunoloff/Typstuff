#pragma once

// What the LaTeX editor reads from the syntax tree (engine/src/latex_syntax, pt_latex_context,
// pt_latex_definitions, pt_latex_catalog): what is at a position, what a text defines, and the
// commands and environments offered before a document defines any. Positions are UTF-16.

#include <QString>
#include <QVariantMap>

#include <optional>
#include <vector>

namespace typstuff::latex {

// The argument a position is in: its command ("\ref"), which of its {…} (or […]) it is, and
// what it names ("environment", "reference", "label", "citation", "file", "package", or empty).
struct Argument {
    QString command;
    int index{0};
    bool optional{false};
    QString role;
    qsizetype start{0}; // its inside
    qsizetype end{0};
};

struct Context {
    enum class Mode { Prose, Math, Verbatim, Comment };
    Mode mode{Mode::Prose};
    QString environment; // the innermost around it
    // The command name the position ends or is inside ("\fo"), and where it is.
    QString command;
    qsizetype commandStart{0};
    qsizetype commandEnd{0};
    std::optional<Argument> argument;
};
[[nodiscard]] Context contextAt(const QString &text, qsizetype position);

// A definition: a command's (name "\foo") or an environment's (name "lemma"); its detail
// ("Lemma" for \newtheorem{lemma}{Lemma}).
struct Defined {
    bool environment{false};
    QString name;
    QString detail;
    int arguments{0};
    qsizetype nameStart{0};
    qsizetype nameEnd{0};
    qsizetype start{0};
    qsizetype end{0};
};
[[nodiscard]] std::vector<Defined> definitions(const QString &text);

struct CatalogCommand {
    QString name;
    QString apply; // a snippet: ${name} a place to type
    QString detail;
    bool math{false};
};
struct CatalogEnvironment {
    QString name;
    QString detail;
    bool math{false};
    QString line; // what a line of its body starts with ("\item ")
};
struct Catalog {
    std::vector<CatalogCommand> commands;
    std::vector<CatalogEnvironment> environments;
};
// Read once.
[[nodiscard]] const Catalog &catalog();

// What surrounds a position (pt_latex_inspect), in the shape of Typst's inspection
// (typst::inspectAt: mode, calls innermost first, reference, labelled), with "math" ({start, end,
// innerStart, innerEnd, block}, else null) and "link" ({start, end, targetStart, targetEnd,
// bodyStart, bodyEnd, hasBody, label}, else null) besides.
[[nodiscard]] QVariantMap inspectAt(const QString &text, qsizetype position);

// The preamble's settings (pt_latex_preamble), for the style panel: [{group, start, end, list,
// items: [{key, value}]}], each part {start, end, text}.
[[nodiscard]] QVariantList preambleSettings(const QString &text);

// The project's typstuff.sty (pt_latex_ai_package): typstuff's AI requests, \ai{…} and
// \aiconversation{…}, which add nothing where the document is compiled elsewhere.
[[nodiscard]] QString aiPackage();

// The space and breaks a text asks for, as the margin's markers show Typst's (spacersOf):
// [{name: "v" (\vspace, \smallskip…), "h" (\hspace) or "pagebreak" (\newpage, \clearpage,
// \pagebreak), range: {start, end}}], none in comments.
[[nodiscard]] QVariantList spacers(const QString &text);

} // namespace typstuff::latex
