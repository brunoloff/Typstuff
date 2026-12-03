#pragma once

#include "doc/attribution.hpp"
#include "git/git.hpp"

#include <QByteArray>
#include <QString>
#include <QStringList>

#include <map>
#include <optional>
#include <vector>

namespace typstuff::project {

// A git submodule inside a project folder (a book's shared template, say): its folder, as a
// project path, and the commit the project's commit points it at (its gitlink).
struct Submodule {
    QString path;
    QByteArray commit;
    bool operator==(const Submodule &) const = default;
};

// The submodules among a commit's files (mode 160000 entries).
[[nodiscard]] std::vector<Submodule> submodulesIn(const git::TreeFiles &files);
// Whether a project path is inside one of the submodules.
[[nodiscard]] bool insideSubmodule(const QString &path, const std::vector<Submodule> &submodules);
// The submodule's own repository, if it is checked out in the project folder.
[[nodiscard]] std::optional<git::Repository> openSubmodule(const QString &folder,
                                                           const QString &path);
// The submodules' text files as of their gitlinks, as project paths ("common/book.typ"); those
// not checked out (or lacking the commit) have none.
[[nodiscard]] doc::Texts submoduleTexts(const QString &folder,
                                        const std::vector<Submodule> &submodules);
// What tells peers' starting texts apart besides the commit: each submodule's commit, or
// "missing" where it is not checked out; empty without submodules.
[[nodiscard]] QByteArray submoduleKey(const QString &folder,
                                      const std::vector<Submodule> &submodules);
// The texts inside a folder of the project, with paths relative to it.
[[nodiscard]] doc::Texts textsUnder(const doc::Texts &texts, const QString &folder);

// Commits the stages' changes inside each submodule in its own repository (one commit per
// author who changed something there) and pushes them, then moves a detached checkout along.
// Returns the new commit per submodule path, for the project's gitlinks; or an error, as when
// the submodule's branch moved on its remote.
struct SubmodulePush {
    std::map<QString, QByteArray> gitlinks;
    QString error;
    // What was committed but not pushed, and why, one line each ("common: …").
    QStringList notes;
};
[[nodiscard]] SubmodulePush pushSubmodules(const QString &folder,
                                           const std::vector<Submodule> &submodules,
                                           const std::vector<doc::Stage> &stages,
                                           const git::Signature &committer);

} // namespace typstuff::project
