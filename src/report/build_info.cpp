#include "report/build_info.hpp"

#include "typstuff_build_commit.hpp"

#include <QRegularExpression>

namespace typstuff::report {

BuildInfo buildInfo() {
    return {QStringLiteral(TYPSTUFF_VERSION), QStringLiteral(TYPSTUFF_BUILD_COMMIT),
            TYPSTUFF_RELEASE_BUILD != 0};
}

QString sourceUrl(const BuildInfo &info) {
    const QString repository = QStringLiteral("https://github.com/brunoloff/Typstuff");
    static const QRegularExpression commit(QStringLiteral("^[0-9a-f]{7,40}$"));
    return commit.match(info.commit).hasMatch() ? repository + QStringLiteral("/tree/") + info.commit
                                                : repository;
}

} // namespace typstuff::report
