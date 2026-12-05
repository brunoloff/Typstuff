#pragma once

#include <QString>
#include <QStringList>

#include <functional>
#include <map>

namespace typstuff::text {

// How a theorem-like function of the project is called, as its definition reads.
struct TheoremHelper {
    // Its parameters before the statement, which comes last (`theorem(name, body)`: "name").
    QStringList before;
    // A named parameter that says which kind it is ("kind", "type", "variant", "supplement",
    // as in `theorem(kind: "Theorem", body)`), or "" for none; and whether its default is
    // capitalised (then a lemma is "Lemma", else "lemma").
    QString kind;
    bool capitalKind{true};
    // What it makes can be referred to (@label): a figure, as theorem packages make; not a
    // function of the project's whose body makes no figure (a block, say).
    bool referable{true};
    bool operator==(const TheoremHelper &) const = default;
};

// What inserting an article's parts must know of a project, read from its files' text.
struct ArticleSetup {
    // Theorem-like functions the project defines or imports by name ("theorem", "lemma",
    // "definition", "corollary", "proof"): `let theorem = ...`, `let (theorem, lemma) = ...`,
    // an import list naming them, or theorion imported whole (which has them all).
    QStringList theorems;
    // How each of them is called (those not read from a definition of their own: a plain call).
    std::map<QString, TheoremHelper> helpers;
    // Equations are numbered: a `set math.equation(numbering: ...)`.
    bool equationNumbering{false};
    // The .bib file the first `bibliography("...")` reads, as a project path ("" for none).
    QString bibliography;
    // The project's .bib files.
    QStringList bibFiles;
    bool operator==(const ArticleSetup &) const = default;
};

// The setup of a project from its texts by path, reading the document's own files (isSource) and
// its .bib files. Comments are not skipped: this is a reading for choosing what to insert, not
// Typst's own.
[[nodiscard]] ArticleSetup articleSetup(const std::map<QString, QString> &texts,
                                        const std::function<bool(const QString &)> &isSource);

} // namespace typstuff::text
