#include "latex/latex_article.hpp"

#include "latex/latex_editing.hpp"

#include <QDir>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSet>

namespace typstuff::latex {
namespace {

// The packages a text loads (\usepackage{a,b} and \RequirePackage).
QSet<QString> packagesOf(const QString &text) {
    static const QRegularExpression loads(
        QStringLiteral("\\\\(?:usepackage|RequirePackage)\\s*(?:\\[[^\\]]*\\])?\\s*\\{([^}]*)\\}"));
    QSet<QString> found;
    for (auto it = loads.globalMatch(text); it.hasNext();)
        for (const QString &name : it.next().captured(1).split(QLatin1Char(',')))
            found.insert(name.trimmed());
    return found;
}

// The .bib files a text names, as project paths from the main file's folder.
QStringList bibliographiesOf(const QString &text, const QString &folder) {
    static const QRegularExpression names(
        QStringLiteral("\\\\(addbibresource|bibliography)\\s*(?:\\[[^\\]]*\\])?\\s*\\{([^}]*)\\}"));
    QStringList found;
    for (auto it = names.globalMatch(text); it.hasNext();) {
        const QRegularExpressionMatch match = it.next();
        for (QString name : match.captured(2).split(QLatin1Char(','))) {
            name = name.trimmed();
            if (!name.endsWith(QStringLiteral(".bib")))
                name += QStringLiteral(".bib");
            found << QDir::cleanPath(
                folder == QStringLiteral(".") ? name : folder + QLatin1Char('/') + name);
        }
    }
    return found;
}

} // namespace

ArticleSetup articleSetup(const Texts &texts, const QString &mainFile) {
    ArticleSetup setup;
    QSet<QString> packages;
    const QString folder = QFileInfo(mainFile).path();
    for (const auto &[path, text] : texts) {
        if (path.endsWith(QStringLiteral(".bib")))
            setup.bibFiles << path;
        if (!isLatexFile(path))
            continue;
        packages.unite(packagesOf(text));
        for (const Defined &d : definitions(text))
            if (d.environment && !setup.theorems.contains(d.name))
                setup.theorems << d.name;
        const QStringList named = bibliographiesOf(text, folder);
        if (setup.bibliography.isEmpty() && !named.isEmpty())
            setup.bibliography = named.first();
    }
    setup.amsthm = packages.contains(QStringLiteral("amsthm"));
    setup.graphicx = packages.contains(QStringLiteral("graphicx")) ||
                     packages.contains(QStringLiteral("graphics"));
    setup.biblatex = packages.contains(QStringLiteral("biblatex"));
    if (setup.amsthm)
        setup.theorems << QStringLiteral("proof");
    if (const auto main = texts.find(mainFile); main != texts.end()) {
        setup.beginDocument = main->second.indexOf(QStringLiteral("\\begin{document}"));
        setup.endDocument = main->second.lastIndexOf(QStringLiteral("\\end{document}"));
    }
    return setup;
}

std::vector<Insertion> bibliographyInsertions(const ArticleSetup &setup, const QString &mainFile,
                                              const QString &target) {
    if (setup.endDocument < 0)
        return {};
    const QString named = QDir(QFileInfo(mainFile).path()).relativeFilePath(target);
    if (!setup.biblatex)
        return {
            {setup.endDocument, QStringLiteral("\\bibliographystyle{plain}\n\\bibliography{%1}\n")
                                    .arg(named.chopped(4))}};
    std::vector<Insertion> edits{{setup.endDocument, QStringLiteral("\\printbibliography\n")}};
    if (setup.beginDocument >= 0)
        edits.push_back({setup.beginDocument, QStringLiteral("\\addbibresource{%1}\n").arg(named)});
    return edits;
}

} // namespace typstuff::latex
