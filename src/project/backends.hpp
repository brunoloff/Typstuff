#pragma once

// Which engine compiles a project: the one for its main file's language.

#include "document/document_world.hpp"
#include "typst/typst_world.hpp"

#include <QString>

namespace typstuff::project {

enum class Backend { None, Typst };

// The engine for a main file, by its name.
[[nodiscard]] Backend backendOf(const QString &path);
// Whether a file can be the document's entry point: a Typst source.
[[nodiscard]] bool isMainCandidate(const QString &path, const QString &text);
// The main file a project of that backend usually has (main.typ); none for None.
[[nodiscard]] QString usualMainFile(Backend backend);
// Makes the backend's world.
[[nodiscard]] document::WorldFactory worldFactory(Backend backend,
                                                  const typst::WorldOptions &options);

} // namespace typstuff::project
