#include "report/build_info.hpp"

#include "peertype_build_commit.hpp"

namespace peertype::report {

BuildInfo buildInfo() {
    return {QStringLiteral(PEERTYPE_VERSION), QStringLiteral(PEERTYPE_BUILD_COMMIT),
            PEERTYPE_RELEASE_BUILD != 0};
}

} // namespace peertype::report
