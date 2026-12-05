#pragma once

// What a LaTeX project has for the Insert menu's parts (as text::articleSetup reads a Typst
// one's): its theorem-like environments, the packages that matter (amsthm, graphicx, biblatex),
// its bibliography, and where its main file's preamble and body end.

#include "latex/latex_ide.hpp"

#include <QStringList>

namespace typstuff::latex {

struct ArticleSetup {
    // The theorem-like environments the project defines (\newtheorem), and "proof" with amsthm.
    QStringList theorems;
    bool amsthm{false};
    bool graphicx{false};
    bool biblatex{false};
    // The .bib file the first \addbibresource or \bibliography reads, as a project path ("" for
    // none); the project's .bib files.
    QString bibliography;
    QStringList bibFiles;
    // In the main file: where \begin{document} and \end{document} start (-1 without them).
    qsizetype beginDocument{-1};
    qsizetype endDocument{-1};
    bool operator==(const ArticleSetup &) const = default;
};
[[nodiscard]] ArticleSetup articleSetup(const Texts &texts, const QString &mainFile);

// What a project with no bibliography yet needs so that a new entry in target (a .bib project
// path) is listed: with biblatex, \addbibresource before \begin{document} and \printbibliography
// before \end{document}; else BibTeX's \bibliographystyle and \bibliography before
// \end{document}. Each {at, text} in the main file, the later first (so that each position
// holds when they are made in order); none without \end{document}.
struct Insertion {
    qsizetype at{0};
    QString text;
    bool operator==(const Insertion &) const = default;
};
[[nodiscard]] std::vector<Insertion>
bibliographyInsertions(const ArticleSetup &setup, const QString &mainFile, const QString &target);

} // namespace typstuff::latex
