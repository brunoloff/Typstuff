#include "project/publish.hpp"

#include "language/language.hpp"
#include "project/folder_files.hpp"
#include "project/submodules.hpp"
#include "text/outline.hpp"

#include <QDateTime>
#include <QStringList>

#include <algorithm>
#include <set>

namespace typstuff::project {
namespace {

QString trackingRef(const Target &target) {
    return QStringLiteral("refs/typstuff/remote/") + target.branch;
}

QString trailers(const std::vector<doc::Author> &authors) {
    QStringList lines;
    for (const doc::Author &author : authors)
        lines << QStringLiteral("Co-authored-by: %1 <%2>").arg(author.name, author.email);
    return lines.join(QLatin1Char('\n'));
}

// The authors of what `from` lacks of `to`, newest first, and when the newest was made.
RemoteNews newsBetween(const Target &target, const QByteArray &from, const QByteArray &to) {
    RemoteNews news;
    const auto commits = target.repository.log(QString::fromLatin1(from + ".." + to), 200);
    news.commits = static_cast<int>(commits.size());
    for (const git::CommitInfo &commit : commits)
        if (!commit.isMerge() && !news.authors.contains(commit.author.name))
            news.authors << commit.author.name;
    const QString when = commits.empty() ? QString()
                                         : QDateTime::fromSecsSinceEpoch(commits.front().commitTime)
                                               .toString(QStringLiteral("HH:mm"));
    news.label =
        QStringLiteral("%1/%2 (%3, %4)")
            .arg(target.remote, target.branch, news.authors.join(QStringLiteral(", ")), when);
    return news;
}

} // namespace

QString withTrailer(const QString &message) {
    return message +
           (message.contains(QStringLiteral("\n\n")) ? QStringLiteral("\n")
                                                     : QStringLiteral("\n\n")) +
           typstuffTrailer;
}

QString authorKey(const QString &name, const QString &email) {
    return QStringLiteral("%1 <%2>").arg(name, email);
}

namespace {

// The headings of the sections an edit of a file falls in, as it reads after it: "Intro,
// Results", at most two named ("Intro, Results, …"); "" when the file has no headings there.
QString sectionsTouched(const doc::FileChange &change, const QString &text) {
    const std::vector<text::OutlineEntry> entries =
        language::languageFor(change.path).outline(change.path, text);
    const int first = text::sectionAt(entries, change.path, change.position);
    const int last = text::sectionAt(entries, change.path, change.position + change.inserted.size());
    QStringList names;
    for (int i = std::max(first, 0); first >= 0 && i <= last; ++i)
        if (entries[static_cast<std::size_t>(i)].kind == text::OutlineEntry::Kind::Heading)
            names << entries[static_cast<std::size_t>(i)].text;
    if (names.size() > 2)
        return names.mid(0, 2).join(QStringLiteral(", ")) + QStringLiteral(", …");
    return names.join(QStringLiteral(", "));
}

} // namespace

QString defaultMessage(const doc::Texts &before, const doc::Texts &after) {
    const std::vector<doc::FileChange> changes = doc::differences(before, after);
    QStringList changed;
    for (const doc::FileChange &change : changes)
        changed << change.path;
    if (changed.size() > 2)
        return QStringLiteral("Edit %1 files").arg(changed.size());
    QString message = QStringLiteral("Edit ") + changed.join(QStringLiteral(" and "));
    // One file edited: where in it, so that commits can be told apart in the history.
    if (changes.size() == 1 && changes.front().kind == doc::FileChange::Kind::Edited) {
        const auto text = after.find(changes.front().path);
        const QString sections = text == after.end() ? QString() : sectionsTouched(changes.front(), text->second);
        if (!sections.isEmpty())
            message += QStringLiteral(": ") + sections;
    }
    return message;
}

namespace {

// What git keeps for the folder's text files when building a tree.
git::TreeFiles textFiles(const Target &target, const doc::Texts &texts) {
    git::TreeFiles files = target.base.isEmpty()
                               ? git::TreeFiles()
                               : target.repository.files(target.base, target.prefix);
    const std::vector<Submodule> submodules = submodulesIn(files);
    std::erase_if(files, [&](const auto &entry) {
        return target.baseTexts.contains(entry.first) || texts.contains(entry.first);
    });
    for (const auto &[path, text] : texts)
        if (!insideSubmodule(path, submodules))
            files[path] = {QStringLiteral("100644"), target.repository.writeBlob(text.toUtf8())};
    for (const auto &[path, commit] : target.gitlinks)
        files[path] = {QStringLiteral("160000"), commit};
    return files;
}

bool checkedOut(const Target &target) { return target.repository.currentBranch() == target.branch; }

// Moves the local branch from where it is to tip if tip contains it.
bool moveLocalBranch(const Target &target, const QByteArray &tip) {
    const QString ref = QStringLiteral("refs/heads/") + target.branch;
    const std::optional<QByteArray> local = target.repository.resolve(ref);
    if (local && !target.repository.isAncestor(*local, tip))
        return false;
    // When the branch is checked out its index follows, unless something was staged.
    const bool resetIndex =
        local && checkedOut(target) &&
        target.repository
                .run({QStringLiteral("diff-index"), QStringLiteral("--cached"),
                      QStringLiteral("--quiet"), QString::fromLatin1(*local), QStringLiteral("--")},
                     {}, {0, 1})
                .exitCode == 0;
    if (!target.repository.updateRef(ref, tip, local.value_or(QByteArray())))
        return false;
    if (resetIndex)
        target.repository.run({QStringLiteral("read-tree"), QString::fromLatin1(tip)});
    return true;
}

} // namespace

QByteArray treeWithTexts(const Target &target, const doc::Texts &texts) {
    return target.repository.replaceSubtree(target.base, target.prefix, textFiles(target, texts));
}

QByteArray commitAutosave(const Target &target, const QByteArray &parent, const doc::Texts &texts,
                          const std::vector<doc::Author> &authors,
                          const git::Signature &committer) {
    const QByteArray from = parent.isEmpty() ? target.base : parent;
    QString message = QStringLiteral("Autosave by typstuff\n\n") + typstuffTrailer;
    if (!authors.empty())
        message += QStringLiteral("\n") + trailers(authors);
    std::vector<QByteArray> parents;
    if (!from.isEmpty())
        parents.push_back(from);
    return target.repository.commit(
        {treeWithTexts(target, texts), parents, message, committer, committer});
}

QByteArray commitStages(const Target &target, const std::vector<doc::Stage> &stages,
                        const git::Signature &committer,
                        const std::map<QString, QString> &messages) {
    QByteArray tip = target.base;
    doc::Texts previous = target.baseTexts;
    for (const doc::Stage &stage : stages) {
        std::vector<QByteArray> parents;
        if (!tip.isEmpty())
            parents.push_back(tip);
        const git::Signature author{stage.author.name, stage.author.email};
        const auto given = messages.find(authorKey(author.name, author.email));
        const QString message = given != messages.end() && !given->second.trimmed().isEmpty()
                                    ? given->second.trimmed()
                                    : defaultMessage(previous, stage.texts);
        tip = target.repository.commit(
            {treeWithTexts(target, stage.texts), parents, withTrailer(message), author, committer});
        previous = stage.texts;
    }
    return tip;
}

QString liveRef(const QString &branch) {
    return QStringLiteral("refs/heads/typstuff/live/") + branch;
}

PublishOutcome publish(const Target &target, const QByteArray &tip) {
    const git::Repository &repository = target.repository;
    if (!repository.hasRemote(target.remote)) {
        moveLocalBranch(target, tip);
        return {};
    }
    for (int attempt = 0; attempt < 5; ++attempt) {
        if (repository.fetch(target.remote, target.branch, trackingRef(target))) {
            const QByteArray remote =
                repository.resolve(trackingRef(target)).value_or(QByteArray());
            if (remote != target.base && !repository.isAncestor(remote, tip))
                return {PublishStatus::Diverged, remote};
        }
        const git::PushResult pushed =
            repository.push(target.remote, QString::fromLatin1(tip), target.branch);
        if (pushed == git::PushResult::Pushed) {
            repository.updateRef(trackingRef(target), tip);
            moveLocalBranch(target, tip);
            return {};
        }
        if (pushed == git::PushResult::CheckedOut) {
            moveLocalBranch(target, tip);
            return {PublishStatus::Pushed, {}, true};
        }
    }
    throw git::GitError(QStringLiteral("git push"), 1, QStringLiteral("the remote kept moving"));
}

void publishLive(const Target &target, const QByteArray &tip) {
    const QString ref = liveRef(target.branch);
    target.repository.updateRef(ref, tip);
    if (target.repository.hasRemote(target.remote))
        target.repository.run({QStringLiteral("push"), QStringLiteral("--quiet"),
                               QStringLiteral("--force"), target.remote,
                               ref + QLatin1Char(':') + ref});
}

bool fastForward(const Target &target, const QByteArray &tip) {
    if (target.repository.hasRemote(target.remote))
        target.repository.fetch(target.remote, target.branch, trackingRef(target));
    return target.repository.resolve(QString::fromLatin1(tip)).has_value() &&
           moveLocalBranch(target, tip);
}

doc::Texts textsAt(const Target &target, const QByteArray &commit) {
    const git::TreeFiles files = target.repository.files(commit, target.prefix);
    std::vector<QByteArray> ids;
    for (const auto &[path, file] : files)
        if (isTextPath(path) && !isHiddenPath(path))
            ids.push_back(file.blob);
    const auto contents = target.repository.blobs(ids);
    Binaries bytes;
    for (const auto &[path, file] : files)
        if (const auto found = contents.find(file.blob);
            isTextPath(path) && !isHiddenPath(path) && found != contents.end())
            bytes[path] = found->second;
    return classify(bytes).texts;
}

MergeResult mergeWithRemote(const Target &target, const QByteArray &tip,
                            const QByteArray &remoteTip, const git::Signature &committer,
                            const QString &oursLabel) {
    const QString theirsLabel = newsBetween(target, target.base, remoteTip).label;
    const doc::Texts ours = textsAt(target, tip);
    const doc::Texts theirs = textsAt(target, remoteTip);
    std::set<QString> paths;
    for (const doc::Texts *texts : {&target.baseTexts, &ours, &theirs})
        for (const auto &[path, text] : *texts)
            paths.insert(path);
    MergeResult result;
    const auto get = [](const doc::Texts &texts, const QString &path) -> std::optional<QString> {
        const auto found = texts.find(path);
        return found == texts.end() ? std::nullopt : std::optional(found->second);
    };
    for (const QString &path : paths) {
        const auto base = get(target.baseTexts, path), o = get(ours, path), t = get(theirs, path);
        if (o == t || o == base) {
            if (t)
                result.texts[path] = *t;
        } else if (t == base) {
            if (o)
                result.texts[path] = *o;
        } else if (!o || !t) {
            result.texts[path] = o ? *o : *t; // deleted on one side, changed on the other: keep it
            result.conflicts = true;
        } else {
            const git::MergeOutcome merged =
                git::mergeTexts(base.value_or(QString()), *o, *t, oursLabel, theirsLabel);
            result.texts[path] = merged.text;
            result.conflicts |= merged.conflicts;
        }
    }
    Target onRemote = target;
    onRemote.base = remoteTip;
    onRemote.baseTexts = theirs;
    result.commit = target.repository.commit(
        {treeWithTexts(onRemote, result.texts),
         {tip, remoteTip},
         withTrailer(QStringLiteral("Merge changes from %1/%2").arg(target.remote, target.branch)),
         committer,
         committer});
    return result;
}

std::map<QString, QByteArray> filesAt(const Target &target, const QByteArray &commit) {
    const git::TreeFiles files = target.repository.files(commit, target.prefix);
    std::vector<QByteArray> ids;
    for (const auto &[path, file] : files)
        if (file.mode != QStringLiteral("160000"))
            ids.push_back(file.blob);
    const auto contents = target.repository.blobs(ids);
    std::map<QString, QByteArray> bytes;
    for (const auto &[path, file] : files)
        if (const auto found = contents.find(file.blob); found != contents.end())
            bytes[path] = found->second;
    return bytes;
}

RemoteNews checkRemote(const Target &target) {
    if (!target.repository.hasRemote(target.remote) ||
        !target.repository.fetch(target.remote, target.branch, trackingRef(target)))
        return {};
    const QByteArray remote = target.repository.resolve(trackingRef(target)).value_or(QByteArray());
    if (remote.isEmpty() || remote == target.base ||
        target.repository.isAncestor(remote, target.base))
        return {};
    return newsBetween(target, target.base, remote);
}

} // namespace typstuff::project
