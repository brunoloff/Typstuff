#include "report/project_state.hpp"

#include "git/git.hpp"
#include "text/line_diff.hpp"

#include <QDir>

#include <set>
#include <vector>

namespace peertype::report {
namespace {

using text::DiffLine;

// A run of diff lines shown together, from line oldStart / newStart (from 1).
struct Hunk {
    int oldStart{0};
    int newStart{0};
    std::vector<DiffLine> lines;
};

std::vector<Hunk> hunks(const std::vector<DiffLine> &lines, int context) {
    const auto n = static_cast<int>(lines.size());
    std::vector<bool> keep(lines.size(), false);
    for (int i = 0; i < n; ++i)
        if (lines[i].kind != DiffLine::Kind::Same)
            for (int j = std::max(0, i - context); j <= std::min(n - 1, i + context); ++j)
                keep[j] = true;
    std::vector<Hunk> result;
    int oldLine = 1;
    int newLine = 1;
    for (int i = 0; i < n; ++i) {
        if (keep[i]) {
            if (i == 0 || !keep[i - 1])
                result.push_back({oldLine, newLine, {}});
            result.back().lines.push_back(lines[i]);
        }
        oldLine += lines[i].kind != DiffLine::Kind::Added ? 1 : 0;
        newLine += lines[i].kind != DiffLine::Kind::Removed ? 1 : 0;
    }
    return result;
}

QString hunkText(const Hunk &hunk) {
    int oldCount = 0;
    int newCount = 0;
    QString body;
    for (const DiffLine &line : hunk.lines) {
        oldCount += line.kind != DiffLine::Kind::Added ? 1 : 0;
        newCount += line.kind != DiffLine::Kind::Removed ? 1 : 0;
        body += QChar(line.kind == DiffLine::Kind::Same    ? u' '
                      : line.kind == DiffLine::Kind::Added ? u'+'
                                                           : u'-');
        body += line.text;
        body += u'\n';
    }
    // An empty side starts at the line before, as diff writes it.
    return QStringLiteral("@@ -%1,%2 +%3,%4 @@\n")
               .arg(oldCount == 0 ? hunk.oldStart - 1 : hunk.oldStart)
               .arg(oldCount)
               .arg(newCount == 0 ? hunk.newStart - 1 : hunk.newStart)
               .arg(newCount) +
           body;
}

QString fileDiff(const QString &path, const std::optional<QString> &before,
                 const std::optional<QString> &after, int context) {
    QString out = QStringLiteral("--- %1\n+++ %2\n")
                      .arg(before ? QStringLiteral("a/") + path : QStringLiteral("/dev/null"),
                           after ? QStringLiteral("b/") + path : QStringLiteral("/dev/null"));
    for (const Hunk &hunk :
         hunks(text::diffLines(before.value_or(QString()), after.value_or(QString())), context))
        out += hunkText(hunk);
    return out;
}

std::optional<QString> textOf(const Texts &texts, const QString &path) {
    const auto found = texts.find(path);
    return found != texts.end() ? std::optional(found->second) : std::nullopt;
}

QString gitText(const git::Repository &repository, const QStringList &arguments) {
    return QString::fromUtf8(repository.run(arguments, {}, {0, 128}).out.trimmed());
}

} // namespace

ProjectState captureProject(const QString &folder, const Texts &texts, const Files &binaries,
                            ProjectLimits limits) {
    ProjectState state{folder, texts, {}, {}};
    qint64 total = 0;
    for (const auto &[path, bytes] : binaries) {
        const auto size = static_cast<qint64>(bytes.size());
        if (size > limits.maxFile || total + size > limits.maxTotal) {
            state.skipped.emplace(path, size);
            continue;
        }
        total += size;
        state.binaries.emplace(path, bytes);
    }
    return state;
}

std::optional<GitState> readGit(const QString &folder) {
    const auto repository = git::Repository::find(folder);
    if (!repository)
        return std::nullopt;
    try {
        GitState state;
        state.root = repository->root();
        state.prefix = QDir(state.root).relativeFilePath(folder);
        if (state.prefix == QStringLiteral("."))
            state.prefix.clear();
        const auto head = repository->resolve(QStringLiteral("HEAD"));
        state.commit = head ? QString::fromLatin1(*head) : QString();
        state.branch = repository->currentBranch().value_or(QString());
        state.status = gitText(*repository, {QStringLiteral("status"), QStringLiteral("--short")});
        if (head)
            state.patch = repository
                              ->run({QStringLiteral("diff"), QStringLiteral("HEAD"),
                                     QStringLiteral("--binary")})
                              .out;
        return state;
    } catch (const git::GitError &error) {
        qWarning("A bug report could not read the repository at %s: %s", qPrintable(folder),
                 error.what());
        return std::nullopt;
    }
}

QStringList changedPaths(const Texts &before, const Texts &after) {
    std::set<QString> paths;
    for (const auto &[path, text] : before)
        if (textOf(after, path) != text)
            paths.insert(path);
    for (const auto &[path, text] : after)
        if (!before.contains(path))
            paths.insert(path);
    return {paths.begin(), paths.end()};
}

QString textDiff(const Texts &before, const Texts &after, int context) {
    QString out;
    for (const QString &path : changedPaths(before, after))
        out += fileDiff(path, textOf(before, path), textOf(after, path), context);
    return out;
}

} // namespace peertype::report
