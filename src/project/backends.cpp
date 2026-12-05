#include "project/backends.hpp"

#include "document/unavailable_world.hpp"

#include <QDir>

#include <algorithm>
#ifdef TYPSTUFF_LATEX
#include "latex/latex_world.hpp"

#include <QThread>
#endif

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
    // LaTeX's are read from the syntax tree (latex/latex_ide.hpp), whatever builds its pages.
    const bool editor = typst || backend == Backend::LaTeX;
    return {.completion = editor,
            .definitions = editor,
            .labelReadings = editor,
            .jumpFromClick = typst};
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

QString searchPathWith(const QString &path, const QString &folder) {
    const QString first = QDir::cleanPath(folder.trimmed());
    if (folder.trimmed().isEmpty() || path.section(QDir::listSeparator(), 0, 0) == first)
        return path;
    return path.isEmpty() ? first : first + QDir::listSeparator() + path;
}

document::WorldFactory worldFactory(Backend backend, const typst::WorldOptions &options,
                                    [[maybe_unused]] const LatexOptions &latex) {
#ifdef TYPSTUFF_LATEX
    // Half the cores, at most four: PhiTeX's threads each hold a share of the document.
    const int threads = std::clamp(QThread::idealThreadCount() / 2, 1, 4);
    if (backend == Backend::LaTeX)
        return [latex, threads] {
            return std::make_unique<latex::World>(latex.cache, threads, latex.shelfDownloads,
                                                  latex.defaultProgram);
        };
#else
    if (backend == Backend::LaTeX)
        return [] {
            return std::make_unique<document::UnavailableWorld>(
                QStringLiteral("This build of typstuff cannot compile LaTeX documents. "
                               "Choose a Typst file to compile instead."));
        };
#endif
    return [options] { return std::make_unique<typst::World>(options); };
}

} // namespace typstuff::project
