#pragma once

#include <QJsonObject>

namespace peertype::report {

// Where a bug happened: this build (version, commit, release or not), Qt, the system and
// platform, the screens and the application's windows (sizes, device pixel ratios), and the
// settings in effect after scrubSettings.
[[nodiscard]] QJsonObject environment(const QJsonObject &settings);

// The settings without who the person is or secrets: name, email and the TURN relay (it may
// hold a password) only say whether they are set.
[[nodiscard]] QJsonObject scrubSettings(QJsonObject settings);

} // namespace peertype::report
