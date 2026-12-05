#pragma once

// What a LaTeX project answers the editor, from the syntax tree over its texts (no engine
// needed): completions, where a name is defined, and what its labels mark. Positions are UTF-16;
// texts: the project's, by path.

#include "document/document_types.hpp"

#include <QString>

#include <map>
#include <optional>
#include <vector>

namespace typstuff::latex {

using Texts = std::map<QString, QString>;

// At a position of a file: the commands (the catalog's and those the project defines) where a
// command name is typed (in math, math's too); environments in \begin{…} (with the body and its
// \end when the name is the last thing in the braces) and \end{…} (the open one first); labels
// in \ref{…} and its kin; the .bib files' keys in \cite{…} and its kin; the project's files in
// \input{…}, \includegraphics{…} and their kin. Nothing in comments and verbatim text.
[[nodiscard]] document::Completions complete(const Texts &texts, const QString &path,
                                             qsizetype position);

// Where what is at a position is defined: a command or environment the project defines, a
// label (from a reference), a .bib entry (from a citation), a file (\input and its kin).
[[nodiscard]] std::optional<document::Definition>
definition(const Texts &texts, const QString &path, qsizetype position);

// Each label the project's LaTeX files define, the main file's first: what it marks ("Figure",
// "Section", a theorem's title) and that element's text (a caption, a heading's title).
[[nodiscard]] std::vector<document::LabelReading> labelReadings(const Texts &texts,
                                                                const QString &mainFile);

// The key of a comma-separated list (\cite{a,b}) a position is in: [start, end).
[[nodiscard]] std::pair<qsizetype, qsizetype> keyAround(const QString &text, qsizetype start,
                                                        qsizetype end, qsizetype position);

// Whether a project path is a LaTeX file.
[[nodiscard]] bool isLatexFile(const QString &path);

} // namespace typstuff::latex
