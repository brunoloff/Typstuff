#pragma once

#include <QString>

namespace peertype::report {

// What this build is: its version (VERSION), the commit it was built from ("unknown" outside a
// git checkout, "-dirty" when it had changes), and whether it is a release (built with
// PEERTYPE_RELEASE_BUILD, as the release workflow does) or a development build.
struct BuildInfo {
    QString version;
    QString commit;
    bool release{false};
};

[[nodiscard]] BuildInfo buildInfo();

} // namespace peertype::report
