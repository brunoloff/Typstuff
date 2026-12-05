#include "language/latex_language.hpp"
#include "language/typst_language.hpp"

namespace typstuff::language {

const Language &typstLanguage() {
    static const TypstLanguage typst;
    return typst;
}

const Language &latexLanguage() {
    static const LatexLanguage latex;
    return latex;
}

const Language &plainLanguage() {
    static const PlainLanguage plain;
    return plain;
}

const Language &languageFor(const QString &path) {
    if (path.endsWith(QStringLiteral(".typ")))
        return typstLanguage();
    for (const char *suffix : {".tex", ".sty", ".cls"})
        if (path.endsWith(QLatin1StringView(suffix)))
            return latexLanguage();
    return plainLanguage();
}

} // namespace typstuff::language
