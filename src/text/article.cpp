#include "text/article.hpp"

#include <QDir>
#include <QRegularExpression>

#include <algorithm>

namespace peertype::text {
namespace {

const QStringList theoremNames{QStringLiteral("theorem"), QStringLiteral("lemma"),
                               QStringLiteral("definition"), QStringLiteral("corollary"),
                               QStringLiteral("proof")};

// The parts of a parameter list split at its top-level commas, trimmed.
QStringList parameters(const QString &list) {
    QStringList parts;
    int depth = 0;
    qsizetype from = 0;
    for (qsizetype i = 0; i <= list.size(); ++i) {
        const QChar c = i < list.size() ? list[i] : QLatin1Char(',');
        depth += QStringLiteral("([{").contains(c) ? 1 : QStringLiteral(")]}").contains(c) ? -1 : 0;
        if (c == QLatin1Char(',') && depth == 0) {
            if (const QString part = list.mid(from, i - from).trimmed(); !part.isEmpty())
                parts.append(part);
            from = i + 1;
        }
    }
    return parts;
}

// A function defined as `let name(parameters) = body`, read from its parameters (after the
// opening parenthesis at `open`) and the start of its body.
TheoremHelper helperAt(const QString &text, qsizetype open) {
    static const QStringList kinds{QStringLiteral("kind"), QStringLiteral("type"),
                                   QStringLiteral("variant"), QStringLiteral("supplement")};
    static const QRegularExpression nextLet(QStringLiteral("\\n\\s*#?let\\s"));
    int depth = 0;
    qsizetype close = open;
    for (; close < text.size() && (depth > 0 || close == open); ++close)
        depth += text[close] == QLatin1Char('(') ? 1 : text[close] == QLatin1Char(')') ? -1 : 0;
    TheoremHelper helper;
    QStringList positional;
    for (const QString &part : parameters(text.mid(open + 1, close - open - 2))) {
        const QString name = part.section(QLatin1Char(':'), 0, 0).trimmed();
        const QString value = part.section(QLatin1Char(':'), 1).trimmed();
        if (!part.contains(QLatin1Char(':')) && !part.startsWith(QStringLiteral("..")))
            positional.append(part);
        else if (kinds.contains(name) && helper.kind.isEmpty()) {
            helper.kind = name;
            const auto letter = std::find_if(value.cbegin(), value.cend(), [](QChar c) { return c.isLetter(); });
            helper.capitalKind = value.startsWith(QStringLiteral("none")) || letter == value.cend() || letter->isUpper();
        } else if ((name == QStringLiteral("name") || name == QStringLiteral("title")) && helper.named.isEmpty()) {
            helper.named = name;
        }
    }
    helper.before = positional.mid(0, std::max<qsizetype>(0, positional.size() - 1));
    const qsizetype end = text.indexOf(nextLet, close);
    helper.referable = text.mid(close, (end < 0 ? text.size() : end) - close).contains(QStringLiteral("figure("));
    return helper;
}

// The names a text defines or imports by name among theoremNames, with how those it defines
// as functions of its own are called (helpers).
QStringList definedIn(const QString &text, std::map<QString, TheoremHelper> &helpers) {
    static const QRegularExpression single(QStringLiteral("\\blet\\s+([\\w-]+)\\s*[=(]"));
    static const QRegularExpression lists(
        QStringLiteral("\\blet\\s*\\(([^)]*)\\)\\s*=|#?import\\s+\"[^\"]*\"\\s*:\\s*([^\\n]*)"));
    static const QRegularExpression theorion(
        QStringLiteral("#?import\\s+\"@preview/theorion:[^\"]*\"\\s*:\\s*\\*"));
    if (theorion.match(text).hasMatch())
        return theoremNames;
    QStringList names;
    for (auto it = single.globalMatch(text); it.hasNext();) {
        const auto match = it.next();
        names.append(match.captured(1));
        if (theoremNames.contains(match.captured(1)) && text[match.capturedEnd() - 1] == QLatin1Char('('))
            helpers[match.captured(1)] = helperAt(text, match.capturedEnd() - 1);
    }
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
        for (const QString &name : definedIn(text, setup.helpers))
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
