// Workspace: starting out: a new project from a starter, what Settings shows of LaTeX's engine
// (whether this build has it, where TeX Live is), and where this build's source is.
#include "project/starter.hpp"
#include "report/build_info.hpp"
#include "ui/workspace.hpp"

#include <QDir>
#include <QFileInfo>
#include <QStandardPaths>
#include <QUrl>

namespace typstuff::ui {

bool Workspace::latexEngine() {
#ifdef TYPSTUFF_LATEX
    return true;
#else
    return false;
#endif
}

QString Workspace::sourceUrl() { return report::sourceUrl(report::buildInfo()); }

QString Workspace::texLiveIn(const QString &chosen) {
    const QStringList where =
        chosen.trimmed().isEmpty() ? QStringList() : QStringList{chosen.trimmed()};
    const QString tex = QStandardPaths::findExecutable(QStringLiteral("tex"), where);
    return tex.isEmpty() ? QString() : QFileInfo(tex).absolutePath();
}

bool Workspace::newProject(const QString &folderOrUrl, const QString &kind) {
    const QUrl url(folderOrUrl);
    const QString typed = url.isLocalFile() ? url.toLocalFile() : folderOrUrl.trimmed();
    const QString folder =
        typed.startsWith(QStringLiteral("~/")) ? QDir::home().filePath(typed.mid(2)) : typed;
    const QString why = project::writeStarter(folder, kind);
    if (!why.isEmpty()) {
        showMessage(QStringLiteral("The project cannot be made in %1: %2.")
                        .arg(QDir::toNativeSeparators(folder), why));
        return false;
    }
    return openFolder(folder);
}

} // namespace typstuff::ui
