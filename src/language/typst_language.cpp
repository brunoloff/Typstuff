#include "language/typst_language.hpp"

#include "text/spelling.hpp"
#include "typst/inspect.hpp"

namespace typstuff::language {

Features TypstLanguage::features() const {
    return {.formatBar = true,
            .cards = true,
            .slides = true,
            .pageTyping = true,
            .labels = true,
            .sectionMoves = true};
}

QString TypstLanguage::bracketPairs() const { return QStringLiteral("()[]{}\"\"$$"); }

std::vector<document::Highlight> TypstLanguage::highlight(const QString &text) const {
    return typst::World::highlight(text);
}

std::vector<text::OutlineEntry> TypstLanguage::outline(const QString &path,
                                                       const QString &text) const {
    return text::outlineOf(path, text);
}

// Only Typst files are the document's.
std::vector<text::OutlineEntry>
TypstLanguage::documentOutline(const std::map<QString, QString> &texts,
                               const QString &mainFile) const {
    return text::outlineOf(texts, mainFile, [](const QString &path) {
        return &languageFor(path) == &typstLanguage();
    });
}

std::vector<Range> TypstLanguage::prose(const QString &text) const { return typst::proseOf(text); }

QString TypstLanguage::writtenIn(const QString &text) const { return text::documentLanguage(text); }

bool TypstLanguage::isLabelName(const QString &name) const { return text::isLabelName(name); }

std::vector<text::TextEdit> TypstLanguage::labelRenames(const QString &text, const QString &from,
                                                        const QString &to) const {
    return text::labelRenames(text, from, to);
}

// `<name>` defines it, `@name` refers to it.
std::vector<LabelUse> TypstLanguage::labelUses(const QString &text, const QString &name) const {
    std::vector<LabelUse> uses;
    for (const text::TextEdit &found : text::labelRenames(text, name, name))
        uses.push_back(
            {found.start - 1, found.start > 0 && text[found.start - 1] == QLatin1Char('<')});
    return uses;
}

// (most texts have none: the parse is skipped for them)
std::vector<text::AiCall> TypstLanguage::aiCalls(const QString &text) const {
    if (!text.contains(QStringLiteral("#ai")))
        return {};
    return text::aiCalls(text);
}

} // namespace typstuff::language
