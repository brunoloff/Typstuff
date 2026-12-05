#pragma once

// Which engine compiles a project: the one for its main file's language.

#include "document/document_world.hpp"
#include "language/language.hpp"
#include "typst/typst_world.hpp"

#include <QString>

namespace typstuff::project {

enum class Backend { None, Typst, LaTeX };

// What a backend's compiles answer beyond pages, diagnostics and carets; the interface does not
// ask for the others.
struct Capabilities {
    bool completion{false};
    bool definitions{false};
    bool labelReadings{false}; // what a reference to a label reads ("Table 1")
    bool jumpFromClick{false};
    bool operator==(const Capabilities &) const = default;
};

// The engine for a main file, by its name.
[[nodiscard]] Backend backendOf(const QString &path);
// Whether a file can be the document's entry point: one with its language's extension that
// Language::canBeMain accepts.
[[nodiscard]] bool isMainCandidate(const QString &path, const QString &text);
[[nodiscard]] Capabilities capabilitiesOf(Backend backend);
// The language of the backend's documents (plain for None).
[[nodiscard]] const language::Language &languageOf(Backend backend);
// Makes the backend's world; LaTeX's keeps the formats it makes in latexCache. A backend this
// build lacks (LaTeX without TYPSTUFF_LATEX) gets a world whose compiles fail and say so.
[[nodiscard]] document::WorldFactory
worldFactory(Backend backend, const typst::WorldOptions &options, const QString &latexCache);

} // namespace typstuff::project
