#include "project/backends.hpp"

#include "document/unavailable_world.hpp"

#include <QRegularExpression>

namespace typstuff::project {

Backend backendOf(const QString &path) {
    if (path.endsWith(QStringLiteral(".typ")))
        return Backend::Typst;
    if (path.endsWith(QStringLiteral(".tex")))
        return Backend::LaTeX;
    return Backend::None;
}

bool isMainCandidate(const QString &path, const QString &text) {
    // At a line's start, so that a commented-out one does not count.
    static const QRegularExpression documentClass(QStringLiteral(R"(^[ \t]*\\documentclass\b)"),
                                                  QRegularExpression::MultilineOption);
    switch (backendOf(path)) {
    case Backend::Typst:
        return true;
    case Backend::LaTeX:
        return documentClass.match(text).hasMatch();
    case Backend::None:
        return false;
    }
    return false;
}

QString usualMainFile(Backend backend) {
    switch (backend) {
    case Backend::Typst:
        return QStringLiteral("main.typ");
    case Backend::LaTeX:
        return QStringLiteral("main.tex");
    case Backend::None:
        return {};
    }
    return {};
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
