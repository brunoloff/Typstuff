#include "report/environment.hpp"

#include "report/build_info.hpp"

#include <QGuiApplication>
#include <QJsonArray>
#include <QLocale>
#include <QScreen>
#include <QSysInfo>
#include <QWindow>

namespace typstuff::report {
namespace {

QJsonObject size(const QSize &s) {
    return {{QStringLiteral("width"), s.width()}, {QStringLiteral("height"), s.height()}};
}

QJsonArray screens() {
    QJsonArray list;
    for (const QScreen *screen : QGuiApplication::screens())
        list.append(
            QJsonObject{{QStringLiteral("name"), screen->name()},
                        {QStringLiteral("size"), size(screen->size())},
                        {QStringLiteral("devicePixelRatio"), screen->devicePixelRatio()},
                        {QStringLiteral("primary"), screen == QGuiApplication::primaryScreen()}});
    return list;
}

QJsonArray windows() {
    QJsonArray list;
    for (const QWindow *window : QGuiApplication::topLevelWindows())
        if (window->isVisible())
            list.append(
                QJsonObject{{QStringLiteral("title"), window->title()},
                            {QStringLiteral("size"), size(window->size())},
                            {QStringLiteral("devicePixelRatio"), window->devicePixelRatio()},
                            {QStringLiteral("active"), window->isActive()},
                            {QStringLiteral("screen"),
                             window->screen() != nullptr ? window->screen()->name() : QString()}});
    return list;
}

QJsonObject build() {
    const BuildInfo info = buildInfo();
    return {{QStringLiteral("version"), info.version},
            {QStringLiteral("commit"), info.commit},
            {QStringLiteral("release"), info.release},
            {QStringLiteral("qtBuilt"), QStringLiteral(QT_VERSION_STR)},
            {QStringLiteral("qtRunning"), QString::fromLatin1(qVersion())}};
}

QJsonObject system() {
    QJsonObject variables;
    for (const char *name : {"QT_QPA_PLATFORM", "QT_SCALE_FACTOR", "QT_SCREEN_SCALE_FACTORS",
                             "QT_QUICK_BACKEND", "XDG_SESSION_TYPE", "XDG_CURRENT_DESKTOP"})
        if (qEnvironmentVariableIsSet(name))
            variables.insert(QLatin1StringView(name), qEnvironmentVariable(name));
    return {{QStringLiteral("os"), QSysInfo::prettyProductName()},
            {QStringLiteral("kernel"),
             QSysInfo::kernelType() + QLatin1Char(' ') + QSysInfo::kernelVersion()},
            {QStringLiteral("cpu"), QSysInfo::currentCpuArchitecture()},
            {QStringLiteral("platform"), QGuiApplication::platformName()},
            {QStringLiteral("locale"), QLocale().name()},
            {QStringLiteral("variables"), variables}};
}

} // namespace

QJsonObject scrubSettings(QJsonObject settings) {
    for (const char *key : {"name", "email", "turn", "aiCommand"}) {
        const QLatin1StringView field(key);
        if (settings.contains(field))
            settings.insert(field, settings.value(field).toString().isEmpty()
                                       ? QStringLiteral("(empty)")
                                       : QStringLiteral("(set)"));
    }
    return settings;
}

QJsonObject environment(const QJsonObject &settings) {
    return {{QStringLiteral("build"), build()},
            {QStringLiteral("system"), system()},
            {QStringLiteral("screens"), screens()},
            {QStringLiteral("windows"), windows()},
            {QStringLiteral("settings"), scrubSettings(settings)}};
}

} // namespace typstuff::report
