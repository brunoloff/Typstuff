#include "project/starter.hpp"

#include <QDir>
#include <QFile>

namespace typstuff::project {

Starter starterFor(const QString &kind) {
    if (kind == QStringLiteral("typst"))
        return {QStringLiteral("main.typ"),
                QStringLiteral("#set page(paper: \"a4\")\n#set heading(numbering: \"1.\")\n\n"
                               "= Introduction\n\nWrite here.\n")};
    if (kind == QStringLiteral("latex-article"))
        return {QStringLiteral("main.tex"),
                QStringLiteral(
                    "\\documentclass[11pt]{article}\n\\usepackage[a4paper,margin=2.5cm]{geometry}\n"
                    "\\usepackage{amsmath}\n\\usepackage{graphicx}\n\\usepackage{hyperref}\n\n"
                    "\\title{Title}\n\\author{Author}\n\n\\begin{document}\n\\maketitle\n\n"
                    "\\section{Introduction}\nWrite here.\n\n\\end{document}\n")};
    return {};
}

QString writeStarter(const QString &folder, const QString &kind) {
    const Starter starter = starterFor(kind);
    if (starter.file.isEmpty())
        return QStringLiteral("there is no starter called “%1”").arg(kind);
    QDir dir(folder);
    if (!dir.exists() && !QDir().mkpath(folder))
        return QStringLiteral("the folder cannot be made");
    if (!dir.entryList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden).isEmpty())
        return QStringLiteral("the folder has files already: choose an empty one");
    QFile file(dir.filePath(starter.file));
    if (!file.open(QIODevice::WriteOnly) || file.write(starter.text.toUtf8()) < 0)
        return QStringLiteral("%1 cannot be written: %2").arg(starter.file, file.errorString());
    return {};
}

} // namespace typstuff::project
