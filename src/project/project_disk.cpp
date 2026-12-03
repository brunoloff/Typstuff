// Project: following changes other programs make to the folder's files.
#include "git/git.hpp"
#include "project/project.hpp"

#include <QDir>
#include <QFile>

#include <algorithm>

namespace typstuff::project {

void Project::watchFiles() {
    if (!watcher_.files().isEmpty())
        watcher_.removePaths(watcher_.files());
    const QDir root(folder_);
    QStringList files;
    for (const auto &[path, text] : onDisk_)
        files << root.filePath(path);
    if (!files.isEmpty())
        watcher_.addPaths(files);
}

// Each changed file is merged three ways: what the folder had, what the session has now, and
// what the other program wrote. The result is this device's edit. Returns whether any was.
bool Project::readChangedFiles() {
    bool any = false;
    const QDir root(folder_);
    QStringList files = changedOnDisk_;
    files.removeDuplicates();
    changedOnDisk_.clear();
    for (const QString &file : files) {
        const QString path = root.relativeFilePath(file);
        QFile read(file);
        const auto known = onDisk_.find(path);
        const std::optional<QString> current = doc_->text(path);
        if (known == onDisk_.end() || !current || !read.open(QIODevice::ReadOnly))
            continue; // deleted files are left to the session; it may write them again
        const QString disk = QString::fromUtf8(read.readAll());
        if (disk == known->second)
            continue; // our own save, or no change
        const QString merged =
            *current == known->second
                ? disk
                : git::mergeTexts(known->second, *current, disk, QStringLiteral("session"),
                                  QStringLiteral("disk"))
                      .text;
        known->second = disk;
        const doc::FileChange change = doc::textDifference(path, *current, merged);
        if (!doc_->edit(path, change.position, change.removed, change.inserted))
            continue;
        changed({change}, true, false, mePerson_);
        any = true;
    }
    watchFiles();
    return any;
}

// The folder read again, when asked: what other programs added, changed or removed. New texts
// become this device's added files; removed ones leave the project unless the session changed
// them since (saving writes them back). Other files go to the compiler or leave it. Returns
// whether anything changed.
bool Project::rescan() {
    if (folder_.isEmpty())
        return false;
    const FolderFiles disk = classify(readFolder(folder_));
    const bool binariesChanged = rescanBinaries(disk.binaries);
    const QDir root(folder_);
    for (const auto &[path, text] : onDisk_)
        if (disk.texts.contains(path))
            changedOnDisk_ << root.filePath(path);
    std::vector<doc::FileChange> changes;
    for (const auto &[path, text] : disk.texts)
        if (!doc_->text(path) && doc_->addFile(path, text)) {
            onDisk_[path] = text;
            changes.push_back({doc::FileChange::Kind::Added, path, 0, 0, text});
        }
    for (auto it = onDisk_.begin(); it != onDisk_.end();) {
        const std::optional<QString> text = doc_->text(it->first);
        if (disk.texts.contains(it->first) || text != it->second || !doc_->removeFile(it->first)) {
            ++it;
            continue;
        }
        changes.push_back({doc::FileChange::Kind::Removed, it->first, 0, text->size(), {}});
        it = onDisk_.erase(it);
    }
    changed(changes, true, false, mePerson_);
    const bool textsChanged = readChangedFiles(); // texts changed meanwhile, merged in
    if (binariesChanged && changes.empty()) {
        compiler_.requestCompile();
        emit filesChanged();
    }
    return binariesChanged || !changes.empty() || textsChanged;
}

// The files that are not text as the folder has them now; true if any came, went or changed.
bool Project::rescanBinaries(const Binaries &disk) {
    bool any = false;
    for (auto it = binaries_.begin(); it != binaries_.end();) {
        if (disk.contains(it->first)) {
            ++it;
            continue;
        }
        compiler_.remove(it->first);
        it = binaries_.erase(it);
        any = true;
    }
    for (const auto &[path, bytes] : disk) {
        const auto known = binaries_.find(path);
        if (known != binaries_.end() && known->second == bytes)
            continue;
        binaries_[path] = bytes;
        compiler_.setBytes(path, bytes);
        any = true;
    }
    return any;
}

bool Project::partOfProject(const QString &path) const {
    if (origin_.commit.isEmpty() || doc_->text(path) || origin_.committed.contains(path))
        return true;
    return std::any_of(origin_.submodules.begin(), origin_.submodules.end(),
                       [&path](const Submodule &submodule) {
                           return path.startsWith(submodule.path + QLatin1Char('/'));
                       });
}

} // namespace typstuff::project
