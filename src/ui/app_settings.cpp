#include "ui/app_settings.hpp"

#include "report/build_info.hpp"

namespace typstuff::ui {
namespace {

// Development builds start with bug reports on, releases with them off.
project::Settings defaults() {
    project::Settings settings;
    settings.bugReports = !report::buildInfo().release;
    return settings;
}

} // namespace

AppSettings::AppSettings(QString folder, QString deviceKey, QObject *parent)
    : QObject(parent), folder_(std::move(folder)), deviceKey_(std::move(deviceKey)),
      settings_(project::loadSettings(folder_, defaults())) {}

void AppSettings::setIdentity(const QString &name, const QString &email) {
    shownName_ = name;
    shownEmail_ = email;
    emit identityChanged();
}

void AppSettings::save() {
    try {
        project::saveSettings(folder_, settings_);
    } catch (const std::exception &error) {
        qWarning("typstuff could not save its settings: %s", error.what());
    }
    emit changed();
}

} // namespace typstuff::ui
