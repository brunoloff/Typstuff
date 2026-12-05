#pragma once

// A new project's first file: a Typst document or a LaTeX article, written into an empty
// folder for the project to open.

#include <QString>

namespace typstuff::project {

struct Starter {
    QString file; // its main file's name
    QString text;
};

// The starter of a kind: "typst" or "latex-article"; for another, one with no file.
[[nodiscard]] Starter starterFor(const QString &kind);

// Makes folder (when missing) and writes the kind's starter in it; "" when done, else why not
// (the folder has files already, an unknown kind, a write that failed).
[[nodiscard]] QString writeStarter(const QString &folder, const QString &kind);

} // namespace typstuff::project
