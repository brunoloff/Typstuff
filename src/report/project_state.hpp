#pragma once

#include <QByteArray>
#include <QString>
#include <QStringList>

#include <map>
#include <optional>

namespace typstuff::report {

using Texts = std::map<QString, QString>;    // path in the project -> text
using Files = std::map<QString, QByteArray>; // path in the project -> bytes

// The project as a recording found it: every text as the editors held it (saved or not),
// and its other files (images, fonts) up to a size; larger ones are only listed.
struct ProjectState {
    QString folder;
    Texts texts;
    Files binaries;
    std::map<QString, qint64> skipped; // path -> size in bytes
};

struct ProjectLimits {
    qint64 maxFile{2 * 1024 * 1024};
    qint64 maxTotal{20 * 1024 * 1024};
};

[[nodiscard]] ProjectState captureProject(const QString &folder, const Texts &texts,
                                          const Files &binaries, ProjectLimits limits = {});

// The repository holding a project: the commit checked out and what the working tree changed
// since (a patch from the repository's root, which `git apply --binary` takes).
struct GitState {
    QString root;
    QString prefix; // the project's folder in the repository ("" at its root)
    QString commit; // "" before the first commit
    QString branch; // "" when detached
    QString status; // `git status --short`
    QByteArray patch;
};

// Runs git, so it blocks: call it off the interface thread. nullopt outside a repository.
[[nodiscard]] std::optional<GitState> readGit(const QString &folder);

// The paths whose text differs between two states (added, removed or changed), sorted.
[[nodiscard]] QStringList changedPaths(const Texts &before, const Texts &after);

// A unified diff from before to after, file by file ("a/path", "b/path"), with `context`
// unchanged lines around each change; "" when nothing changed.
[[nodiscard]] QString textDiff(const Texts &before, const Texts &after, int context = 3);

} // namespace typstuff::report
