#include "text/article.hpp"

#include <QDir>
#include <QRegularExpression>

namespace peertype::text {
namespace {

const QStringList theoremNames{QStringLiteral("theorem"), QStringLiteral("lemma"),
                               QStringLiteral("definition"), QStringLiteral("corollary"),
                               QStringLiteral("proof")};

// The names a text defines or imports by name among theoremNames.
QStringList definedIn(const QString &text) {
    static const QRegularExpression single(QStringLiteral("\\blet\\s+([\\w-]+)\\s*[=(]"));
    static const QRegularExpression lists(
        QStringLiteral("\\blet\\s*\\(([^)]*)\\)\\s*=|#?import\\s+\"[^\"]*\"\\s*:\\s*([^\\n]*)"));
    static const QRegularExpression theorion(
        QStringLiteral("#?import\\s+\"@preview/theorion:[^\"]*\"\\s*:\\s*\\*"));
    if (theorion.match(text).hasMatch())
        return theoremNames;
    QStringList names;
    for (auto it = single.globalMatch(text); it.hasNext();)
        names.append(it.next().captured(1));
    for (auto it = lists.globalMatch(text); it.hasNext();) {
        const auto match = it.next();
        const QString list = match.captured(1) + match.captured(2);
        for (const QString &part : list.split(QRegularExpression(QStringLiteral("[,()\\s]+"))))
            names.append(part.section(QStringLiteral(":"), 0, 0)); // `name: other` keeps name
    }
    return names;
}

// A path a file names (`"refs.bib"` in `chapter/a.typ`) as a project path: from the project's
// root when it starts with `/`, else from the file's folder.
QString projectPath(const QString &file, const QString &named) {
    if (named.startsWith(QLatin1Char('/')))
        return QDir::cleanPath(named.mid(1));
    const QString folder = file.contains(QLatin1Char('/')) ? file.section(QLatin1Char('/'), 0, -2)
                                                            : QString();
    return QDir::cleanPath(folder.isEmpty() ? named : folder + QLatin1Char('/') + named);
}

} // namespace

ArticleSetup articleSetup(const std::map<QString, QString> &texts) {
    static const QRegularExpression numbering(
        QStringLiteral("set\\s+math\\.equation\\s*\\([^)]*numbering\\s*:"));
    static const QRegularExpression bibliography(
        QStringLiteral("\\bbibliography\\s*\\(\\s*\\(?\\s*\"([^\"]+\\.bib)\""));
    ArticleSetup setup;
    for (const auto &[path, text] : texts) {
        if (path.endsWith(QStringLiteral(".bib")))
            setup.bibFiles.append(path);
        if (!path.endsWith(QStringLiteral(".typ")))
            continue;
        for (const QString &name : definedIn(text))
            if (theoremNames.contains(name) && !setup.theorems.contains(name))
                setup.theorems.append(name);
        setup.equationNumbering = setup.equationNumbering || numbering.match(text).hasMatch();
        if (const auto found = bibliography.match(text);
            setup.bibliography.isEmpty() && found.hasMatch())
            setup.bibliography = projectPath(path, found.captured(1));
    }
    return setup;
}

} // namespace peertype::text
