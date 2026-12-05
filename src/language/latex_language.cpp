#include "language/latex_language.hpp"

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

} // namespace typstuff::language
