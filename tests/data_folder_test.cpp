// The data folder taken over from the app's old names (src/session/identity.hpp).
#include "session/identity.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>

#include <gtest/gtest.h>

using namespace typstuff;

namespace {

void write(const QString &path, const QByteArray &content) {
    QDir().mkpath(QFileInfo(path).path());
    QFile file(path);
    ASSERT_TRUE(file.open(QIODevice::WriteOnly));
    file.write(content);
}

QByteArray read(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
}

} // namespace

TEST(DataFolder, IsMovedFromPeerTypeOnce) {
    QTemporaryDir root;
    const QDir base(root.path());
    write(base.filePath(QStringLiteral("PeerType/PeerType/device.json")), "{}");
    write(base.filePath(QStringLiteral("PeerType/PeerType/sessions/a")), "secret");
    const QString folder = base.filePath(QStringLiteral("typstuff/typstuff"));
    EXPECT_TRUE(session::adoptOldDataFolder(folder));
    EXPECT_EQ(read(folder + QStringLiteral("/device.json")), "{}");
    EXPECT_EQ(read(folder + QStringLiteral("/sessions/a")), "secret");
    EXPECT_FALSE(QFileInfo::exists(base.filePath(QStringLiteral("PeerType"))));
    EXPECT_FALSE(session::adoptOldDataFolder(folder)); // once
}

TEST(DataFolder, IsMovedFromPeerTexWhenThereIsNoPeerType) {
    QTemporaryDir root;
    const QDir base(root.path());
    write(base.filePath(QStringLiteral("PeerTex/PeerTex/device.json")), "{}");
    const QString folder = base.filePath(QStringLiteral("typstuff/typstuff"));
    EXPECT_TRUE(session::adoptOldDataFolder(folder));
    EXPECT_EQ(read(folder + QStringLiteral("/device.json")), "{}");
}

TEST(DataFolder, AnOldFolderBesideANewOneIsLeftAlone) {
    QTemporaryDir root;
    const QDir base(root.path());
    write(base.filePath(QStringLiteral("PeerType/PeerType/words.txt")), "old\n");
    write(base.filePath(QStringLiteral("typstuff/typstuff/words.txt")), "new\n");
    EXPECT_FALSE(session::adoptOldDataFolder(base.filePath(QStringLiteral("typstuff/typstuff"))));
    EXPECT_EQ(read(base.filePath(QStringLiteral("PeerType/PeerType/words.txt"))), "old\n");
    EXPECT_EQ(read(base.filePath(QStringLiteral("typstuff/typstuff/words.txt"))), "new\n");
}

TEST(DataFolder, NoOldFolderLeavesNothing) {
    QTemporaryDir root;
    const QString folder = QDir(root.path()).filePath(QStringLiteral("typstuff/typstuff"));
    EXPECT_FALSE(session::adoptOldDataFolder(folder));
    EXPECT_FALSE(QFileInfo::exists(folder));
}

// The platform's folder (XDG_DATA_HOME here), as the app names itself.
TEST(DataFolder, TheAppsOwnFolderIsTakenOverWhenItStarts) {
    QTemporaryDir root;
    write(QDir(root.path()).filePath(QStringLiteral("PeerType/PeerType/settings.json")), "{}");
    const QByteArray home = qgetenv("XDG_DATA_HOME"), configured = qgetenv("TYPSTUFF_DATA_DIR");
    const QString app = QCoreApplication::applicationName();
    const QString organization = QCoreApplication::organizationName();
    qputenv("XDG_DATA_HOME", root.path().toUtf8());
    qunsetenv("TYPSTUFF_DATA_DIR");
    QCoreApplication::setApplicationName(QStringLiteral("typstuff"));
    QCoreApplication::setOrganizationName(QStringLiteral("typstuff"));
    const QString folder = session::dataFolder();
    QCoreApplication::setApplicationName(app);
    QCoreApplication::setOrganizationName(organization);
    if (home.isNull())
        qunsetenv("XDG_DATA_HOME");
    else
        qputenv("XDG_DATA_HOME", home);
    if (!configured.isNull())
        qputenv("TYPSTUFF_DATA_DIR", configured);
    EXPECT_EQ(folder, QDir(root.path()).filePath(QStringLiteral("typstuff/typstuff")));
    EXPECT_EQ(read(folder + QStringLiteral("/settings.json")), "{}");
}
