#include "language/latex_language.hpp"

#include "latex/latex_syntax.hpp"

#include <QRegularExpression>

namespace typstuff::language {

bool LatexLanguage::canBeMain(const QString &text) const {
    // At a line's start, so that a commented-out one does not count.
    static const QRegularExpression documentClass(QStringLiteral(R"(^[ \t]*\\documentclass\b)"),
                                                  QRegularExpression::MultilineOption);
    return documentClass.match(text).hasMatch();
}

bool LatexLanguage::isLabelName(const QString &name) const {
    static const QRegularExpression label(QStringLiteral(R"(^[^\s{}\\%#]+$)"));
    return label.match(name).hasMatch();
}

std::vector<document::Highlight> LatexLanguage::highlight(const QString &text) const {
    return latex::highlight(text);
}

std::vector<Range> LatexLanguage::prose(const QString &text) const { return latex::prose(text); }

QString LatexLanguage::writtenIn(const QString &text) const {
    return latex::documentLanguage(text);
}

std::vector<LabelUse> LatexLanguage::labelUses(const QString &text, const QString &name) const {
    std::vector<LabelUse> uses;
    for (const latex::LabelName &found : latex::labels(text))
        if (found.name == name)
            uses.push_back({found.command, found.definition});
    return uses;
}

std::vector<text::TextEdit> LatexLanguage::labelRenames(const QString &text, const QString &from,
                                                        const QString &to) const {
    std::vector<text::TextEdit> edits;
    if (!isLabelName(from) || !isLabelName(to))
        return edits;
    for (const latex::LabelName &found : latex::labels(text))
        if (found.name == from)
            edits.push_back({found.start, found.end, to});
    return edits;
}

} // namespace typstuff::language
