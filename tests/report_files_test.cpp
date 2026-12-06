// Bug reports: the project's state, its repository, the report's folder and what it says.
#include "git_fixture.hpp"
#include "report/bug_report.hpp"
#include "report/build_info.hpp"
#include "report/environment.hpp"

#include <QJsonArray>
#include <QJsonDocument>

#include <gtest/gtest.h>

using namespace typstuff::report;

namespace {

QString read(const QString &folder, const QString &path) {
    QFile file(QDir(folder).filePath(path));
    return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()) : QString();
}

BugReport sampleReport() {
    BugReport report;
    report.message = QStringLiteral("Down jumped to the top; %1 stays as written");
    report.started = QDateTime(QDate(2026, 12, 2), QTime(17, 15, 3));
    report.stopped = report.started.addMSecs(2500);
    report.viewAtStart = {{QStringLiteral("file"), QStringLiteral("main.typ")},
                          {QStringLiteral("cursor"), 4},
                          {QStringLiteral("side"), QStringLiteral("source")},
                          {QStringLiteral("windowWidth"), 1400},
                          {QStringLiteral("windowHeight"), 900}};
    report.start = captureProject(QDir::homePath() + QStringLiteral("/paper"),
                                  {{QStringLiteral("main.typ"), QStringLiteral("= A\n\nOne.\n")},
                                   {QStringLiteral("notes.typ"), QStringLiteral("Notes.\n")}},
                                  {{QStringLiteral("images/a.png"), QByteArray("PNG")}});
    report.end = report.start.texts;
    report.end[QStringLiteral("main.typ")] = QStringLiteral("= A\n\nOne two.\n");
    InputEvent key;
    key.kind = InputEvent::Kind::KeyPress;
    key.key = Qt::Key_Down;
    report.events = {key};
    report.log = {QStringLiteral("+3 warning [default] odd")};
    QImage image(4, 4, QImage::Format_RGB32);
    image.fill(Qt::white);
    report.screenshots = {{QStringLiteral("start"), 0, image},
                          {QStringLiteral("stop"), 2500, image}};
    return report;
}

} // namespace

// The AGPL build's source: the repository at its commit, or the repository alone.
TEST(BuildInfo, TheSourceIsTheCommitsTree) {
    EXPECT_EQ(sourceUrl({QStringLiteral("0.1.1"), QStringLiteral("cb7bfc8"), true}),
              QStringLiteral("https://github.com/brunoloff/Typstuff/tree/cb7bfc8"));
    EXPECT_EQ(sourceUrl({QStringLiteral("0.1.1"), QStringLiteral("cb7bfc8-dirty"), false}),
              QStringLiteral("https://github.com/brunoloff/Typstuff"));
    EXPECT_EQ(sourceUrl({QStringLiteral("0.1.1"), QStringLiteral("unknown"), false}),
              QStringLiteral("https://github.com/brunoloff/Typstuff"));
}

TEST(ProjectState, KeepsSmallFilesAndListsLargeOnes) {
    const ProjectState state =
        captureProject(QStringLiteral("/p"), {{QStringLiteral("a.typ"), QStringLiteral("A")}},
                       {{QStringLiteral("small.png"), QByteArray(10, 'x')},
                        {QStringLiteral("big.png"), QByteArray(100, 'x')},
                        {QStringLiteral("z.png"), QByteArray(30, 'x')}},
                       {50, 35});
    EXPECT_EQ(state.texts.size(), 1U);
    ASSERT_EQ(state.binaries.size(), 1U);
    EXPECT_TRUE(state.binaries.contains(QStringLiteral("small.png")));
    EXPECT_EQ(state.skipped.at(QStringLiteral("big.png")), 100); // over the file limit
    EXPECT_EQ(state.skipped.at(QStringLiteral("z.png")), 30);    // over the total
}

TEST(ProjectState, DiffsShowWhatChanged) {
    const Texts before{{QStringLiteral("a.typ"), QStringLiteral("1\n2\n3\n4\n5\n6\n7\n8\n9\n")},
                       {QStringLiteral("gone.typ"), QStringLiteral("x\n")}};
    Texts after = before;
    after[QStringLiteral("a.typ")] = QStringLiteral("1\n2\n3\n4\nfive\n6\n7\n8\n9\n");
    after.erase(QStringLiteral("gone.typ"));
    after[QStringLiteral("new.typ")] = QStringLiteral("n\n");
    EXPECT_EQ(changedPaths(before, after),
              QStringList({QStringLiteral("a.typ"), QStringLiteral("gone.typ"),
                           QStringLiteral("new.typ")}));
    const QString diff = textDiff(before, after, 1);
    EXPECT_TRUE(diff.contains(
        QStringLiteral("--- a/a.typ\n+++ b/a.typ\n@@ -4,3 +4,3 @@\n 4\n-5\n+five\n 6\n")))
        << diff.toStdString();
    EXPECT_TRUE(
        diff.contains(QStringLiteral("--- a/gone.typ\n+++ /dev/null\n@@ -1,1 +0,0 @@\n-x\n")));
    EXPECT_TRUE(
        diff.contains(QStringLiteral("--- /dev/null\n+++ b/new.typ\n@@ -0,0 +1,1 @@\n+n\n")));
    EXPECT_TRUE(textDiff(before, before).isEmpty());
}

TEST(ProjectState, NoRepositoryOutsideGit) {
    QTemporaryDir folder;
    EXPECT_FALSE(readGit(folder.path()).has_value());
}

class ProjectGit : public typstuff::testing::GitFixture {};

TEST_F(ProjectGit, TheCommitAndTheWorkingTreesChanges) {
    const QByteArray head =
        commitFiles(clone, {{"book/main.typ", "= Book\n"}, {"other.typ", "O\n"}});
    QFile file(QDir(clone).filePath(QStringLiteral("book/main.typ")));
    ASSERT_TRUE(file.open(QIODevice::WriteOnly));
    file.write("= Book\n\nChanged.\n");
    file.close();
    const auto git = readGit(QDir(clone).filePath(QStringLiteral("book")));
    ASSERT_TRUE(git.has_value());
    EXPECT_EQ(git->commit, QString::fromLatin1(head));
    EXPECT_EQ(git->branch, QStringLiteral("main"));
    EXPECT_EQ(git->prefix, QStringLiteral("book"));
    EXPECT_TRUE(git->status.contains(QStringLiteral("book/main.typ")));
    EXPECT_TRUE(git->patch.contains("+Changed.")) << git->patch.toStdString();
}

TEST_F(ProjectGit, ARepositoryWithoutCommits) {
    const auto git = readGit(clone);
    ASSERT_TRUE(git.has_value());
    EXPECT_TRUE(git->commit.isEmpty());
    EXPECT_TRUE(git->patch.isEmpty());
}

TEST(ReportWriter, WritesEveryPart) {
    QTemporaryDir root;
    const QString folder = writeReport(root.path(), sampleReport());
    EXPECT_EQ(QFileInfo(folder).fileName(), QStringLiteral("2026-12-02-171503"));
    for (const char *path :
         {"report.json", "report.md", "events.jsonl", "log.txt", "end.diff", "tst_repro.qml",
          "start/main.typ", "start/notes.typ", "start/images/a.png", "end/main.typ",
          "screenshots/01-start.png", "screenshots/02-stop.png"})
        EXPECT_TRUE(QFileInfo::exists(QDir(folder).filePath(QString::fromLatin1(path)))) << path;
    EXPECT_FALSE(QFileInfo::exists(QDir(folder).filePath(QStringLiteral("end/notes.typ"))));
    EXPECT_FALSE(QFileInfo::exists(QDir(folder).filePath(QStringLiteral("git.patch"))));
    EXPECT_EQ(read(folder, QStringLiteral("start/main.typ")), QStringLiteral("= A\n\nOne.\n"));
    EXPECT_TRUE(read(folder, QStringLiteral("events.jsonl"))
                    .contains(QStringLiteral("\"keyName\":\"Key_Down\"")));
    const QJsonObject json =
        QJsonDocument::fromJson(read(folder, QStringLiteral("report.json")).toUtf8()).object();
    EXPECT_EQ(json[QStringLiteral("message")].toString(), sampleReport().message);
    EXPECT_EQ(json[QStringLiteral("durationMs")].toInt(), 2500);
    EXPECT_EQ(json[QStringLiteral("project")][QStringLiteral("folder")].toString(),
              QStringLiteral("~/paper"));
    EXPECT_EQ(json[QStringLiteral("project")][QStringLiteral("changed")].toArray(),
              QJsonArray({QStringLiteral("main.typ")}));
    EXPECT_TRUE(json[QStringLiteral("git")].isNull());
    // A second report started the same second gets a folder of its own.
    EXPECT_EQ(QFileInfo(writeReport(root.path(), sampleReport())).fileName(),
              QStringLiteral("2026-12-02-171503-2"));
}

TEST(ReportWriter, LeavesNothingWhenItFails) {
    QTemporaryDir root;
    BugReport report = sampleReport();
    report.start.texts[QStringLiteral("../../outside.typ")] = QStringLiteral("no");
    EXPECT_THROW(writeReport(root.path(), report), std::runtime_error);
    EXPECT_TRUE(QDir(root.path()).isEmpty());
    QFile blocker(root.filePath(QStringLiteral("file")));
    ASSERT_TRUE(blocker.open(QIODevice::WriteOnly));
    blocker.close();
    EXPECT_THROW(writeReport(blocker.fileName(), sampleReport()), std::runtime_error);
}

TEST(ReportText, MarkdownKeepsTheMessageAsWritten) {
    const QString text = reportMarkdown(sampleReport(), QStringLiteral("r"));
    EXPECT_TRUE(text.contains(QStringLiteral("Down jumped to the top; %1 stays as written")));
    EXPECT_TRUE(text.contains(QStringLiteral("Changed during it: main.typ.")));
    EXPECT_TRUE(text.contains(QStringLiteral("1 events, 1 log lines, 2 screenshots")));
    BugReport withGit = sampleReport();
    withGit.git = GitState{QStringLiteral("/r"),
                           QStringLiteral("paper"),
                           QStringLiteral("abc"),
                           QStringLiteral("main"),
                           {},
                           QByteArray("diff")};
    EXPECT_TRUE(reportMarkdown(withGit, QStringLiteral("r"))
                    .contains(QStringLiteral("commit `abc` (folder `paper`)")));
}

TEST(ReportText, PlacesAndHome) {
    const ReproPlace place = reproPlace(sampleReport().viewAtStart);
    EXPECT_EQ(place.file, QStringLiteral("main.typ"));
    EXPECT_EQ(place.cursor, 4);
    EXPECT_EQ(place.anchor, -1); // not given
    EXPECT_EQ(place.window, QSize(1400, 900));
    EXPECT_EQ(withoutHome(QDir::homePath() + QStringLiteral("/a")), QStringLiteral("~/a"));
    EXPECT_EQ(withoutHome(QStringLiteral("/elsewhere")), QStringLiteral("/elsewhere"));
}

TEST(Environment, SettingsLoseWhoAndSecrets) {
    const QJsonObject settings =
        scrubSettings({{QStringLiteral("name"), QStringLiteral("Ana")},
                       {QStringLiteral("email"), QString()},
                       {QStringLiteral("turn"), QStringLiteral("u:pw@host")},
                       {QStringLiteral("aiCommand"), QStringLiteral("tool --key secret")},
                       {QStringLiteral("wrapLines"), true}});
    EXPECT_EQ(settings[QStringLiteral("name")].toString(), QStringLiteral("(set)"));
    EXPECT_EQ(settings[QStringLiteral("email")].toString(), QStringLiteral("(empty)"));
    EXPECT_EQ(settings[QStringLiteral("turn")].toString(), QStringLiteral("(set)"));
    EXPECT_EQ(settings[QStringLiteral("aiCommand")].toString(), QStringLiteral("(set)"));
    EXPECT_TRUE(settings[QStringLiteral("wrapLines")].toBool());
    EXPECT_FALSE(scrubSettings({}).contains(QStringLiteral("name")));
    const QJsonObject all = environment({{QStringLiteral("email"), QStringLiteral("a@b.c")}});
    EXPECT_FALSE(all[QStringLiteral("build")][QStringLiteral("version")].toString().isEmpty());
    EXPECT_FALSE(all[QStringLiteral("build")][QStringLiteral("commit")].toString().isEmpty());
    EXPECT_FALSE(QJsonDocument(all).toJson().contains("a@b.c"));
    EXPECT_FALSE(all[QStringLiteral("system")][QStringLiteral("platform")].toString().isEmpty());
}
