#include "project/submodules.hpp"

#include "project/publish.hpp"

#include <QDir>
#include <QFileInfo>

namespace peertype::project {
namespace {

// The branch a submodule's commits go to: the one checked out, or else the one its remote
// names as its default (a submodule is usually checked out detached), or else main.
QString branchOf(const git::Repository &repository) {
    if (const auto branch = repository.currentBranch())
        return *branch;
    const QByteArray head = repository
                                .run({QStringLiteral("symbolic-ref"), QStringLiteral("-q"),
                                      QStringLiteral("refs/remotes/origin/HEAD")},
                                     {}, {0, 1, 128})
                                .out.trimmed();
    const QByteArray prefix = "refs/remotes/origin/";
    return head.startsWith(prefix) ? QString::fromUtf8(head.mid(prefix.size()))
                                   : QStringLiteral("main");
}

// The stages that change something inside the submodule, with its texts only.
std::vector<doc::Stage> stagesInside(const std::vector<doc::Stage> &stages, const QString &path,
                                     doc::Texts previous) {
    std::vector<doc::Stage> inside;
    for (const doc::Stage &stage : stages) {
        doc::Texts texts = textsUnder(stage.texts, path);
        if (texts == previous)
            continue;
        previous = texts;
        inside.push_back({stage.author, std::move(texts)});
    }
    return inside;
}

// A detached checkout still at the old commit moves to the new one, its index too (unless
// something was staged there), so that the submodule shows no changes.
void follow(const git::Repository &repository, const QByteArray &from, const QByteArray &to) {
    if (repository.currentBranch() || repository.resolve(QStringLiteral("HEAD")) != from)
        return;
    const bool clean =
        repository
            .run({QStringLiteral("diff-index"), QStringLiteral("--cached"),
                  QStringLiteral("--quiet"), QStringLiteral("HEAD"), QStringLiteral("--")},
                 {}, {0, 1})
            .exitCode == 0;
    repository.run({QStringLiteral("update-ref"), QStringLiteral("--no-deref"),
                    QStringLiteral("HEAD"), QString::fromLatin1(to)});
    if (clean)
        repository.run({QStringLiteral("read-tree"), QString::fromLatin1(to)});
}

} // namespace

std::vector<Submodule> submodulesIn(const git::TreeFiles &files) {
    std::vector<Submodule> found;
    for (const auto &[path, file] : files)
        if (file.mode == QStringLiteral("160000"))
            found.push_back({path, file.blob});
    return found;
}

bool insideSubmodule(const QString &path, const std::vector<Submodule> &submodules) {
    return std::any_of(submodules.begin(), submodules.end(), [&path](const Submodule &s) {
        return path.startsWith(s.path + QLatin1Char('/'));
    });
}

std::optional<git::Repository> openSubmodule(const QString &folder, const QString &path) {
    const QString dir = QDir(folder).filePath(path);
    if (!QFileInfo::exists(dir + QStringLiteral("/.git")))
        return std::nullopt;
    const std::optional<git::Repository> repository = git::Repository::find(dir);
    if (!repository ||
        QFileInfo(repository->root()).canonicalFilePath() != QFileInfo(dir).canonicalFilePath())
        return std::nullopt;
    return repository;
}

doc::Texts submoduleTexts(const QString &folder, const std::vector<Submodule> &submodules) {
    doc::Texts texts;
    for (const Submodule &submodule : submodules) {
        const auto repository = openSubmodule(folder, submodule.path);
        if (!repository || !repository->resolve(QString::fromLatin1(submodule.commit)))
            continue;
        const Target target{*repository, {}, {}, QStringLiteral("origin"), submodule.commit, {}};
        for (const auto &[path, text] : textsAt(target, submodule.commit))
            texts[submodule.path + QLatin1Char('/') + path] = text;
    }
    return texts;
}

QByteArray submoduleKey(const QString &folder, const std::vector<Submodule> &submodules) {
    QByteArray key;
    for (const Submodule &submodule : submodules) {
        const auto repository = openSubmodule(folder, submodule.path);
        const bool there =
            repository && repository->resolve(QString::fromLatin1(submodule.commit)).has_value();
        key += '|' + submodule.path.toUtf8() + '@' +
               (there ? submodule.commit : QByteArray("missing"));
    }
    return key;
}

doc::Texts textsUnder(const doc::Texts &texts, const QString &folder) {
    doc::Texts inside;
    const QString prefix = folder + QLatin1Char('/');
    for (const auto &[path, text] : texts)
        if (path.startsWith(prefix))
            inside[path.mid(prefix.size())] = text;
    return inside;
}

SubmodulePush pushSubmodules(const QString &folder, const std::vector<Submodule> &submodules,
                             const std::vector<doc::Stage> &stages,
                             const git::Signature &committer) {
    SubmodulePush result;
    for (const Submodule &submodule : submodules) {
        const auto repository = openSubmodule(folder, submodule.path);
        if (!repository) {
            result.error = QStringLiteral("%1 is not checked out").arg(submodule.path);
            return result;
        }
        Target target{*repository,      {}, branchOf(*repository), QStringLiteral("origin"),
                      submodule.commit, {}};
        target.baseTexts = textsAt(target, submodule.commit);
        const auto inside = stagesInside(stages, submodule.path, target.baseTexts);
        if (inside.empty())
            continue;
        const QByteArray tip = commitStages(target, inside, committer);
        PublishOutcome outcome;
        try {
            outcome = publish(target, tip);
        } catch (const std::exception &error) {
            result.error = QStringLiteral("%1: %2").arg(submodule.path, QString::fromUtf8(error.what()));
            return result;
        }
        if (outcome.status != PublishStatus::Pushed) {
            result.error = QStringLiteral("%1 has new commits on origin/%2: update it first")
                               .arg(submodule.path, target.branch);
            return result;
        }
        if (outcome.keptHere)
            result.notes << QStringLiteral(
                                "%1: committed in this project's copy only, since its origin "
                                "has %2 checked out. Pull it there to bring it over.")
                                .arg(submodule.path, target.branch);
        follow(*repository, submodule.commit, tip);
        result.gitlinks[submodule.path] = tip;
    }
    return result;
}

} // namespace peertype::project
