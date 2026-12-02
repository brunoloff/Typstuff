#include "project/history.hpp"

#include <QStringList>
#include <QTimeZone>

#include <cstdlib>
#include <set>

namespace peertype::project {
namespace {

constexpr qint64 pushWindow = 5 * 60;

bool samePush(const git::CommitInfo &first, const git::CommitInfo &next) {
    return madeByScribe(first) && madeByScribe(next) &&
           first.committer.email == next.committer.email &&
           first.committer.name == next.committer.name &&
           std::abs(first.commitTime - next.commitTime) <= pushWindow;
}

// Whether `older` is another save of `newer`'s: the scribe's commits of one author with one
// message, one right on the other.
bool sameSave(const git::CommitInfo &newer, const git::CommitInfo &older) {
    return madeByScribe(newer) && madeByScribe(older) && !newer.isMerge() && !older.isMerge() &&
           newer.subject == older.subject && newer.author.name == older.author.name &&
           newer.author.email == older.author.email && !newer.parents.empty() &&
           newer.parents.front() == older.hash;
}

std::vector<HistoryEntry> collapseSaves(const std::vector<git::CommitInfo> &commits) {
    std::vector<HistoryEntry> entries;
    const git::CommitInfo *previous = nullptr;
    for (const git::CommitInfo &commit : commits) {
        if (previous != nullptr && sameSave(*previous, commit)) {
            HistoryEntry &entry = entries.back();
            ++entry.repeats;
            entry.commit.added += commit.added;
            entry.commit.removed += commit.removed;
            entry.since = commit.parents.empty() ? QByteArray() : commit.parents.front();
        } else {
            entries.push_back(
                {commit, 1, commit.parents.empty() ? QByteArray() : commit.parents.front()});
        }
        previous = &commit;
    }
    return entries;
}

// A push is named by its authors, as its rows are: the scribe that committed for them is a
// device's git identity, which may be another name for the same person.
QString titleOf(const std::vector<HistoryEntry> &entries, const QDateTime &now) {
    const git::CommitInfo &newest = entries.front().commit;
    const QString when = timeLabel(newest.commitTime, now);
    if (!madeByScribe(newest) && !newest.isMerge())
        return when + QStringLiteral(" · committed with git");
    QStringList authors;
    for (const HistoryEntry &entry : entries)
        if (!authors.contains(entry.commit.author.name))
            authors << entry.commit.author.name;
    return when + QStringLiteral(" · ") + authors.join(QStringLiteral(", "));
}

} // namespace

bool madeByScribe(const git::CommitInfo &commit) {
    return commit.viaPeerType || commit.author.email != commit.committer.email ||
           commit.author.name != commit.committer.name;
}

QString timeLabel(qint64 seconds, const QDateTime &now) {
    const QDateTime when = QDateTime::fromSecsSinceEpoch(seconds, now.timeZone());
    const QString time = when.toString(QStringLiteral("HH:mm"));
    const qint64 days = when.date().daysTo(now.date());
    if (days == 0)
        return QStringLiteral("Today, ") + time;
    if (days == 1)
        return QStringLiteral("Yesterday, ") + time;
    if (when.date().year() == now.date().year())
        return when.toString(QStringLiteral("d MMM, ")) + time;
    return when.toString(QStringLiteral("d MMM yyyy"));
}

std::vector<HistoryGroup> groupHistory(const std::vector<git::CommitInfo> &commits,
                                       const QDateTime &now) {
    std::vector<HistoryGroup> groups;
    for (HistoryEntry &entry : collapseSaves(commits)) {
        if (groups.empty() || !samePush(groups.back().entries.front().commit, entry.commit))
            groups.push_back({{}, {}});
        groups.back().entries.push_back(std::move(entry));
    }
    for (HistoryGroup &group : groups)
        group.title = titleOf(group.entries, now);
    return groups;
}

std::vector<FileDiff> diffTexts(const doc::Texts &before, const doc::Texts &after, int context) {
    std::set<QString> paths;
    for (const doc::Texts *texts : {&before, &after})
        for (const auto &[path, text] : *texts)
            paths.insert(path);
    std::vector<FileDiff> diffs;
    for (const QString &path : paths) {
        const auto old = before.find(path);
        const auto now = after.find(path);
        const QString a = old == before.end() ? QString() : old->second;
        const QString b = now == after.end() ? QString() : now->second;
        if (a == b && (old == before.end()) == (now == after.end()))
            continue;
        FileDiff diff{path, {}, 0, 0};
        const std::vector<text::DiffLine> all = text::diffLines(a, b);
        for (const text::DiffLine &line : all) {
            diff.added += line.kind == text::DiffLine::Kind::Added ? 1 : 0;
            diff.removed += line.kind == text::DiffLine::Kind::Removed ? 1 : 0;
        }
        diff.lines = text::withContext(all, context);
        diffs.push_back(std::move(diff));
    }
    return diffs;
}

} // namespace peertype::project
