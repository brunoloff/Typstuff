#include "language/typst_language.hpp"

namespace typstuff::language {

const Language &typstLanguage() {
    static const TypstLanguage typst;
    return typst;
}

const Language &plainLanguage() {
    static const PlainLanguage plain;
    return plain;
}

const Language &languageFor(const QString &path) {
    return path.endsWith(QStringLiteral(".typ")) ? typstLanguage() : plainLanguage();
}

} // namespace typstuff::language
