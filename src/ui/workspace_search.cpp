// Workspace: searching the project's texts.
#include "ui/workspace.hpp"

namespace typstuff::ui {

text::SearchOptions searchOptions(const QVariantMap &options) {
    return {options.value(QStringLiteral("matchCase")).toBool(),
            options.value(QStringLiteral("wholeWord")).toBool()};
}

QVariantList Workspace::search(const QString &query, const QString &first,
                               const QVariantMap &options) const {
    const bool every = options.value(QStringLiteral("everyMatch")).toBool();
    QVariantList hits;
    for (const text::SearchHit &hit :
         text::search(project_->doc().texts(), query, every ? 1000 : 200, first,
                      searchOptions(options), every))
        hits.append(QVariantMap{{QStringLiteral("path"), hit.path},
                                {QStringLiteral("position"), static_cast<int>(hit.position)},
                                {QStringLiteral("line"), hit.line},
                                {QStringLiteral("preview"), hit.preview},
                                {QStringLiteral("matchStart"), static_cast<int>(hit.matchStart)},
                                {QStringLiteral("matchLength"), static_cast<int>(query.size())},
                                {QStringLiteral("onLine"), hit.onLine}});
    return hits;
}

QString Workspace::caseLike(const QString &match, const QString &replacement) const {
    return text::caseLike(match, replacement);
}

QVariantMap Workspace::searchCounts(const QString &query, const QVariantMap &options) const {
    QVariantMap counts;
    for (const auto &[path, count] :
         text::matchCounts(project_->doc().texts(), query, searchOptions(options)))
        counts.insert(path, count);
    return counts;
}

} // namespace typstuff::ui
