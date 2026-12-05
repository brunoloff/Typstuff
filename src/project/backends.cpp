#include "project/backends.hpp"

namespace typstuff::project {

Backend backendOf(const QString &path) {
    return &language::languageFor(path) == &language::typstLanguage() ? Backend::Typst
                                                                      : Backend::None;
}

bool isMainCandidate(const QString &path, const QString &text) {
    return language::languageFor(path).canBeMain(text);
}

Capabilities capabilitiesOf(Backend backend) {
    const bool typst = backend == Backend::Typst;
    return {
        .completion = typst, .definitions = typst, .labelReadings = typst, .jumpFromClick = typst};
}

const language::Language &languageOf(Backend backend) {
    return backend == Backend::Typst ? language::typstLanguage() : language::plainLanguage();
}

document::WorldFactory worldFactory(Backend /*backend*/, const typst::WorldOptions &options) {
    return [options] { return std::make_unique<typst::World>(options); };
}

} // namespace typstuff::project
