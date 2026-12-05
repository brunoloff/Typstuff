#include "project/backends.hpp"

namespace typstuff::project {

Backend backendOf(const QString &path) {
    return path.endsWith(QStringLiteral(".typ")) ? Backend::Typst : Backend::None;
}

bool isMainCandidate(const QString &path, const QString & /*text*/) {
    return backendOf(path) == Backend::Typst;
}

QString usualMainFile(Backend backend) {
    return backend == Backend::Typst ? QStringLiteral("main.typ") : QString();
}

document::WorldFactory worldFactory(Backend /*backend*/, const typst::WorldOptions &options) {
    return [options] { return std::make_unique<typst::World>(options); };
}

} // namespace typstuff::project
