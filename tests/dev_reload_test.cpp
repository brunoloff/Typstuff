#include "ui/dev_reload.hpp"

#include <QCoreApplication>
#include <QDeadlineTimer>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTemporaryDir>

#include <gtest/gtest.h>

using typstuff::ui::DevReload;

namespace {

// Writes the "program" anew, executable, dated later than now (as a build that just finished).
void build(const QString &path, const QByteArray &bytes) {
    QFile file(path);
    ASSERT_TRUE(file.open(QIODevice::WriteOnly));
    file.write(bytes);
    file.flush(); // written before it is dated
    file.setPermissions(file.permissions() | QFileDevice::ExeOwner);
    file.setFileTime(QDateTime::currentDateTime().addSecs(10), QFileDevice::FileModificationTime);
}

bool becomesReady(const DevReload &reload, int ms) {
    const QDeadlineTimer deadline(ms);
    while (!reload.ready() && !deadline.hasExpired())
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
    return reload.ready();
}

class DevReloadTest : public ::testing::Test {
  protected:
    void SetUp() override {
        ASSERT_TRUE(root.isValid());
        program = root.filePath(QStringLiteral("typstuff"));
        QFile file(program);
        ASSERT_TRUE(file.open(QIODevice::WriteOnly));
        file.write("old");
    }
    QTemporaryDir root;
    QString program;
};

} // namespace

TEST_F(DevReloadTest, ANewBuildOfTheProgramIsReadyOnceItSettles) {
    DevReload reload(program, root.path(), true);
    EXPECT_TRUE(reload.available());
    EXPECT_FALSE(reload.ready());
    build(program, "new build");
    EXPECT_TRUE(becomesReady(reload, 5000));
}

TEST_F(DevReloadTest, AProgramReplacedByAnotherFileIsSeenToo) {
    DevReload reload(program, root.path(), true);
    const QString linked = root.filePath(QStringLiteral("typstuff.tmp"));
    build(linked, "linked elsewhere");
    ASSERT_TRUE(QFile::remove(program));
    ASSERT_TRUE(QFile::rename(linked, program));
    EXPECT_TRUE(becomesReady(reload, 5000));
}

TEST_F(DevReloadTest, AReleaseBuildDoesNotWatch) {
    DevReload reload(program, root.path(), false);
    EXPECT_FALSE(reload.available());
    build(program, "new build");
    EXPECT_FALSE(becomesReady(reload, 2500));
}

TEST_F(DevReloadTest, ReloadKeepsTheViewAndStartsTheProgramOnTheProject) {
    DevReload reload(program, root.path(), true);
    EXPECT_FALSE(reload.relaunchCommand().has_value()) << "nothing to start before a reload";
    QObject::connect(&reload, &DevReload::viewWanted, [&reload] {
        reload.setProperty("view", QVariantMap{{QStringLiteral("file"), QStringLiteral("main.typ")},
                                               {QStringLiteral("cursor"), 42}});
    });
    reload.reload(QStringLiteral("/projects/notes"));
    const auto command = reload.relaunchCommand();
    ASSERT_TRUE(command.has_value());
    EXPECT_EQ(command->program, program);
    EXPECT_EQ(command->arguments, QStringList{QStringLiteral("/projects/notes")});
    const QString kept = command->environment.value(QStringLiteral("TYPSTUFF_RELOAD_VIEW"));
    ASSERT_FALSE(kept.isEmpty());

    // The new program reads the view back, once.
    qputenv("TYPSTUFF_RELOAD_VIEW", kept.toLocal8Bit());
    DevReload next(program, root.path(), true);
    EXPECT_EQ(next.restored().value(QStringLiteral("file")).toString(), QStringLiteral("main.typ"));
    EXPECT_EQ(next.restored().value(QStringLiteral("cursor")).toInt(), 42);
    EXPECT_FALSE(QFile::exists(kept)) << "for one start only";
    EXPECT_FALSE(qEnvironmentVariableIsSet("TYPSTUFF_RELOAD_VIEW")) << "not passed on";
}

TEST_F(DevReloadTest, NoProjectOpenStartsTheProgramAlone) {
    DevReload reload(program, root.path(), true);
    reload.reload(QString());
    ASSERT_TRUE(reload.relaunchCommand().has_value());
    EXPECT_TRUE(reload.relaunchCommand()->arguments.isEmpty());
}

TEST_F(DevReloadTest, AnUnreadableViewRestoresNothing) {
    const QString kept = root.filePath(QStringLiteral("broken.json"));
    QFile file(kept);
    ASSERT_TRUE(file.open(QIODevice::WriteOnly));
    file.write("{not json");
    file.close();
    qputenv("TYPSTUFF_RELOAD_VIEW", kept.toLocal8Bit());
    DevReload reload(program, root.path(), true);
    EXPECT_TRUE(reload.restored().isEmpty());
    EXPECT_FALSE(QFile::exists(kept));
}
