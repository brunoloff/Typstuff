// The whole app under Qt Quick Test: each tests/app/tst_*.qml file opens typstuff's real main
// window (Main.qml) against a project made for it in a temporary folder, drives it with keys
// and clicks, and checks the editor, the pages' cursor and the cards. The workspace is the
// app's own, with its data folder in a temporary folder and the network off.
#include "app_fixture.hpp"
#include "session/identity.hpp"
#include "ui/page_images.hpp"
#include "ui/workspace.hpp"

#include <QFontDatabase>
#include <QGuiApplication>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickStyle>
#include <QTemporaryDir>
#include <QtQml/qqmlextensionplugin.h>
#include <QtQuickTest/quicktest.h>

#include <memory>

Q_IMPORT_QML_PLUGIN(TypstuffPlugin)

namespace {

class Setup : public QObject {
    Q_OBJECT
  public slots:
    void applicationAvailable() {
        if (!data_.isValid())
            qFatal("No temporary folder for the app's data");
        qputenv("TYPSTUFF_DATA_DIR", data_.path().toLocal8Bit());
        qputenv("TYPSTUFF_NETWORK", "off");
        // The AI assistant's relay is the app (this program is the tests, not it).
        qputenv("TYPSTUFF_MCP_RELAY", TYPSTUFF_RELAY);
        qputenv("TYPSTUFF_NAME", "Tester");
        qputenv("TYPSTUFF_EMAIL", "tester@example.org");
        QQuickStyle::setStyle(QStringLiteral("Basic"));
        for (const char *file : {":/qt/qml/Typstuff/fonts/InterVariable.ttf",
                                 ":/qt/qml/Typstuff/fonts/JetBrainsMono-Variable.ttf",
                                 ":/qt/qml/Typstuff/fonts/tabler-icons-subset.ttf"})
            QFontDatabase::addApplicationFont(QString::fromLatin1(file));
        const auto keys = typstuff::session::loadDeviceKeys(data_.path());
        workspace_ = std::make_unique<typstuff::ui::Workspace>(data_.path(), keys);
        typstuff::ui::Workspace::setInstance(workspace_.get());
    }
    void qmlEngineAvailable(QQmlEngine *engine) {
        engine->addImageProvider(QStringLiteral("pages"),
                                 new typstuff::ui::PageImages(workspace_->pageSource()));
        engine->rootContext()->setContextProperty(QStringLiteral("AppTest"), &fixture_);
    }
    void cleanupTestCase() {
        typstuff::ui::Workspace::setInstance(nullptr);
        workspace_.reset();
    }

  private:
    QTemporaryDir data_;
    typstuff::testing::AppFixture fixture_;
    std::unique_ptr<typstuff::ui::Workspace> workspace_;
};

} // namespace

QUICK_TEST_MAIN_WITH_SETUP(typstuff_app, Setup)

#include "app_test_main.moc"
