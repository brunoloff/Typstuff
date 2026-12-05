#include "project/backends.hpp"

#include "document/unavailable_world.hpp"

namespace typstuff::project {

Backend backendOf(const QString &path) {
    const language::Language &language = language::languageFor(path);
    if (&language == &language::typstLanguage())
        return Backend::Typst;
    if (&language == &language::latexLanguage())
        return Backend::LaTeX;
    return Backend::None;
}

// With the language's own extension: a LaTeX package or class is no document.
bool isMainCandidate(const QString &path, const QString &text) {
    const language::Language &language = language::languageFor(path);
    return path.endsWith(QLatin1Char('.') + language.extension()) && language.canBeMain(text);
}

Capabilities capabilitiesOf(Backend backend) {
    const bool typst = backend == Backend::Typst;
    return {
        .completion = typst, .definitions = typst, .labelReadings = typst, .jumpFromClick = typst};
}

const language::Language &languageOf(Backend backend) {
    switch (backend) {
    case Backend::Typst:
        return language::typstLanguage();
    case Backend::LaTeX:
        return language::latexLanguage();
    case Backend::None:
        return language::plainLanguage();
    }
    return language::plainLanguage();
}

document::WorldFactory worldFactory(Backend backend, const typst::WorldOptions &options) {
    if (backend == Backend::LaTeX)
        return [] {
            return std::make_unique<document::UnavailableWorld>(
                QStringLiteral("This build of typstuff cannot compile LaTeX documents yet. "
                               "Choose a Typst file to compile instead."));
        };
    return [options] { return std::make_unique<typst::World>(options); };
}

} // namespace typstuff::project
