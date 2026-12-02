#pragma once

#include <QString>
#include <QStringList>

#include <map>

namespace peertype::text {

// What inserting an article's parts must know of a project, read from its files' text.
struct ArticleSetup {
    // Theorem-like functions the project defines or imports by name ("theorem", "lemma",
    // "definition", "corollary", "proof"): `let theorem = ...`, `let (theorem, lemma) = ...`,
    // an import list naming them, or theorion imported whole (which has them all).
    QStringList theorems;
    // Equations are numbered: a `set math.equation(numbering: ...)`.
    bool equationNumbering{false};
    // The .bib file the first `bibliography("...")` reads, as a project path ("" for none).
    QString bibliography;
    // The project's .bib files.
    QStringList bibFiles;
    bool operator==(const ArticleSetup &) const = default;
};

// The setup of a project from its texts by path. Comments are not skipped: this is a reading
// for choosing what to insert, not Typst's own.
[[nodiscard]] ArticleSetup articleSetup(const std::map<QString, QString> &texts);

} // namespace peertype::text
