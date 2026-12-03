#include "report/build_info.hpp"

#include "typstuff_build_commit.hpp"

namespace typstuff::report {

BuildInfo buildInfo() {
    return {QStringLiteral(TYPSTUFF_VERSION), QStringLiteral(TYPSTUFF_BUILD_COMMIT),
            TYPSTUFF_RELEASE_BUILD != 0};
}

} // namespace typstuff::report
