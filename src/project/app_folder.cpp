#include "project/app_folder.hpp"

#include <QDir>
#include <QFileInfo>

namespace typstuff::project {

bool adoptOldAppFolder(const QString &projectFolder) {
    const QDir project(projectFolder);
    const QString old = project.filePath(QStringLiteral(".peertype"));
    const QString renamed = project.filePath(QStringLiteral(".typstuff"));
    if (!QFileInfo(old).isDir() || QFileInfo::exists(renamed))
        return false;
    if (QDir().rename(old, renamed))
        return true;
    qWarning("typstuff could not rename %s to %s", qPrintable(old), qPrintable(renamed));
    return false;
}

} // namespace typstuff::project
