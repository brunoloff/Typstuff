#include "app/mcp_relay.hpp"
#include "session/identity.hpp"
#include "ui/page_images.hpp"
#include "ui/workspace.hpp"

#include <QFont>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTimer>
#include <QtQml/qqmlextensionplugin.h>

#include <exception>

Q_IMPORT_QML_PLUGIN(TypstuffPlugin)

namespace {

// The interface's fonts travel with the app (src/ui/fonts, OFL and MIT licensed).
void loadFonts() {
    for (const char *file : {":/qt/qml/Typstuff/fonts/InterVariable.ttf",
                             ":/qt/qml/Typstuff/fonts/JetBrainsMono-Variable.ttf",
                             ":/qt/qml/Typstuff/fonts/tabler-icons-subset.ttf"})
        if (QFontDatabase::addApplicationFont(QString::fromLatin1(file)) < 0)
            qWarning("typstuff could not load the font %s", file);
    QFont font(QStringLiteral("Inter Variable"));
    font.setPixelSize(13);
    QGuiApplication::setFont(font);
}

// TYPSTUFF_SCREENSHOT=file.png saves the window a few seconds after it opens, then quits:
// for checking the interface without a display (QT_QPA_PLATFORM=offscreen). TYPSTUFF_SCREEN
// picks what is shown (see Main.qml).
void screenshotIfRequested(QQmlApplicationEngine &engine) {
    const QString path = qEnvironmentVariable("TYPSTUFF_SCREENSHOT");
    if (path.isEmpty() || engine.rootObjects().isEmpty())
        return;
    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    const int delay = qEnvironmentVariableIsSet("TYPSTUFF_SCREENSHOT_DELAY")
                          ? qEnvironmentVariableIntValue("TYPSTUFF_SCREENSHOT_DELAY")
                          : 4000;
    QTimer::singleShot(delay, window, [window, path] {
        if (!window->grabWindow().save(path))
            qWarning("Could not save the screenshot to %s", qPrintable(path));
        QCoreApplication::exit(0);
    });
}

} // namespace

int main(int argc, char **argv) {
    // `typstuff --mcp <socket>`: the AI assistant's relay for an agent tool, with no window.
    for (int i = 1; i + 1 < argc; ++i)
        if (QByteArray(argv[i]) == "--mcp")
            return typstuff::app::runMcpRelay(argc, argv, QString::fromLocal8Bit(argv[i + 1]));
#if defined(Q_OS_LINUX)
    // File dialogs from the desktop (KDE's, GNOME's...) through its portal, unless chosen.
    if (qEnvironmentVariableIsEmpty("QT_QPA_PLATFORMTHEME"))
        qputenv("QT_QPA_PLATFORMTHEME", "xdgdesktopportal");
#endif
    QGuiApplication app(argc, argv);
    QGuiApplication::setApplicationName(QStringLiteral("typstuff"));
    QGuiApplication::setApplicationVersion(QStringLiteral(TYPSTUFF_VERSION));
    QGuiApplication::setOrganizationName(QStringLiteral("typstuff"));
    // The desktop file names the window's app to the desktop (Wayland's app id), which shows
    // its icon; a launcher of another name (the development one) says so.
    const QString desktopFile = qEnvironmentVariable("TYPSTUFF_DESKTOP_FILE");
    QGuiApplication::setDesktopFileName(
        desktopFile.isEmpty() ? QStringLiteral("io.github.brunoloff.typstuff") : desktopFile);
    // The theme's icon under the app's id when installed (the desktop draws it at any size),
    // else the built-in one: the drawing, and pixel-fitted pictures for the small sizes.
    QIcon builtIn(QStringLiteral(":/icons/typstuff.svg"));
    for (const int size : {16, 22, 24, 32, 48, 64, 128, 256, 512})
        builtIn.addFile(QStringLiteral(":/icons/typstuff-%1.png").arg(size), QSize(size, size));
    const QIcon icon = QIcon::fromTheme(QStringLiteral("io.github.brunoloff.typstuff"), builtIn);
    QGuiApplication::setWindowIcon(icon);
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    loadFonts();

    typstuff::session::DeviceKeys keys;
    try {
        keys = typstuff::session::loadDeviceKeys(typstuff::session::dataFolder());
    } catch (const std::exception &error) {
        qFatal("typstuff cannot use its data folder: %s", error.what());
    }
    typstuff::ui::Workspace workspace(typstuff::session::dataFolder(), keys);
    typstuff::ui::Workspace::setInstance(&workspace);

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("pages"),
                            new typstuff::ui::PageImages(workspace.pageSource()));
    QObject::connect(
        &engine, &QQmlApplicationEngine::objectCreationFailed, &app,
        [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("Typstuff", "Main");
    if (argc > 1)
        workspace.openFolder(QString::fromLocal8Bit(argv[1]));
    // Push what this device answers for before going (docs/design.md, "Leaving"); not when
    // only taking a screenshot.
    if (qEnvironmentVariableIsEmpty("TYPSTUFF_SCREENSHOT"))
        QObject::connect(&app, &QCoreApplication::aboutToQuit, &workspace,
                         [&workspace] { workspace.finish(std::chrono::seconds(15)); });
    screenshotIfRequested(engine);
    const int code = QGuiApplication::exec();
    workspace.reload()->relaunch(); // a development build reloading itself, once all is saved
    return code;
}
