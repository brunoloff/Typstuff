#pragma once

#include <QString>

namespace typstuff::report {

// What this build is: its version (VERSION), the commit it was built from ("unknown" outside a
// git checkout, "-dirty" when it had changes), and whether it is a release (built with
// TYPSTUFF_RELEASE_BUILD, as the release workflow does) or a development build.
struct BuildInfo {
    QString version;
    QString commit;
    bool release{false};
};

[[nodiscard]] BuildInfo buildInfo();

// Where a build's source is, as its licence (the AGPL, for a build with LaTeX's engine) asks it
// be told: the repository at the build's commit, or the repository itself when the commit is
// not known or had changes not committed.
[[nodiscard]] QString sourceUrl(const BuildInfo &info);

} // namespace typstuff::report
