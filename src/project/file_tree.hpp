#pragma once

#include <QSet>
#include <QString>
#include <QStringList>

#include <vector>

namespace typstuff::project {

// A row of the Files panel's tree: a folder or a file, at a depth (0 at the top).
struct TreeRow {
    QString path; // project path; a folder's without a trailing slash
    QString name; // the last part of the path
    int depth{0};
    bool folder{false};
    bool open{true};       // folders: whether their contents are shown
    bool submodule{false}; // a folder that is a git submodule (its own repository)
    bool operator==(const TreeRow &) const = default;
};

// The files and folders as a tree, folders first, then files, each by name (ignoring case).
// Folders come from the files' paths and from `folders` (empty ones the user made); the contents
// of a folder in `collapsed` are left out.
// Folders in submodules are marked so.
[[nodiscard]] std::vector<TreeRow> fileTree(const QStringList &files, const QStringList &folders,
                                            const QSet<QString> &collapsed,
                                            const QStringList &submodules = {});

} // namespace typstuff::project
