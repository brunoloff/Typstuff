#pragma once

#include <QString>

#include <map>

namespace peertype::text {

// For Typst's "unknown variable: name" in one file of a project ({path: text}), when another
// file defines that name with `let`: a hint saying where, and why this file does not see it
// (an included file sees only what it defines or imports). "" otherwise.
[[nodiscard]] QString unknownNameHint(const std::map<QString, QString> &texts, const QString &path,
                                      const QString &message);

} // namespace peertype::text
