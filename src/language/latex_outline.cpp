// LaTeX's outline (LatexLanguage::outline, documentOutline), from the syntax tree's entries.
#include "language/latex_language.hpp"

#include "latex/latex_syntax.hpp"

#include <QDir>
#include <QFileInfo>

#include <algorithm>
#include <limits>
#include <set>

namespace typstuff::language {
namespace {

text::OutlineEntry entryOf(const QString &path, const latex::SyntaxEntry &e) {
    using Kind = text::OutlineEntry::Kind;
    const Kind kind = e.kind == latex::SyntaxEntry::Kind::Figure  ? Kind::Figure
                      : e.kind == latex::SyntaxEntry::Kind::Label ? Kind::Label
                                                                  : Kind::Heading;
    // A beamer frame without a title reads as Typst's untitled slides do.
    const QString text =
        e.slide && e.text.trimmed().isEmpty() ? QStringLiteral("Untitled slide") : e.text;
    return {kind, path, e.position, e.line, e.level, text, e.slide, e.detail};
}

// Headings ranked from 1: the highest the entries have (\section in an article) is 1.
void rankFromOne(std::vector<text::OutlineEntry> &entries) {
    int highest = std::numeric_limits<int>::max();
    for (const text::OutlineEntry &e : entries)
        if (e.kind == text::OutlineEntry::Kind::Heading)
            highest = std::min(highest, e.level);
    for (text::OutlineEntry &e : entries)
        if (e.kind == text::OutlineEntry::Kind::Heading)
            e.level -= highest - 1;
}

// The project path a file brought in names: relative to the main file's folder, as TeX finds it
// from where it runs, with ".tex" added when the name has no such file.
QString broughtIn(const QString &mainFolder, const QString &name,
                  const std::map<QString, QString> &texts) {
    const QString path = QDir::cleanPath(mainFolder.isEmpty() ? name : mainFolder + u'/' + name);
    return texts.contains(path) ? path : path + QStringLiteral(".tex");
}

struct Reading {
    const std::map<QString, QString> &texts;
    QString mainFolder;
    std::vector<text::OutlineEntry> entries;
    std::set<QString> listed;

    // A file's entries, each file it brings in put where it does; each file once.
    void append(const QString &path) {
        const auto file = texts.find(path);
        if (file == texts.end() || !listed.insert(path).second)
            return;
        for (const latex::SyntaxEntry &e : latex::outline(file->second)) {
            if (e.kind == latex::SyntaxEntry::Kind::Include)
                append(broughtIn(mainFolder, e.text, texts));
            else
                entries.push_back(entryOf(path, e));
        }
    }
};

} // namespace

std::vector<text::OutlineEntry> LatexLanguage::outline(const QString &path,
                                                       const QString &text) const {
    std::vector<text::OutlineEntry> entries;
    for (const latex::SyntaxEntry &e : latex::outline(text))
        if (e.kind != latex::SyntaxEntry::Kind::Include)
            entries.push_back(entryOf(path, e));
    rankFromOne(entries);
    text::numberRepeats(entries);
    return entries;
}

std::vector<text::OutlineEntry>
LatexLanguage::documentOutline(const std::map<QString, QString> &texts,
                               const QString &mainFile) const {
    const QString folder = QFileInfo(mainFile).path();
    Reading reading{texts, folder == QStringLiteral(".") ? QString() : folder, {}, {}};
    reading.append(mainFile);
    for (const auto &[path, text] : texts)
        if (path.endsWith(QStringLiteral(".tex")) && !reading.listed.contains(path) &&
            !canBeMain(text))
            reading.append(path);
    rankFromOne(reading.entries);
    text::numberRepeats(reading.entries);
    return reading.entries;
}

} // namespace typstuff::language
