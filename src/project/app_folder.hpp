#pragma once

#include <QString>

namespace typstuff::project {

// Renames the folder the app kept in a project while it was called PeerType (.peertype, with
// the AI history of docs/ai.md) to .typstuff, unless the project has a .typstuff already:
// then the old folder is left alone and the new one used. True when it renamed it; a rename
// that fails is logged.
bool adoptOldAppFolder(const QString &projectFolder);

} // namespace typstuff::project
