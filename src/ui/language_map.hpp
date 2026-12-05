#pragma once

#include "language/language.hpp"
#include "project/backends.hpp"

#include <QVariantMap>

namespace typstuff::ui {

// A language as QML reads it (editor.language, Workspace.language): its id, extension, editing
// marks and features, and when the engine's capabilities are given, those too.
[[nodiscard]] QVariantMap languageMap(const language::Language &language);
[[nodiscard]] QVariantMap languageMap(const language::Language &language,
                                      const project::Capabilities &engine);

} // namespace typstuff::ui
