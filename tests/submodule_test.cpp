#include "doc/attribution.hpp"
#include "git_fixture.hpp"
#include "project/commit_diff.hpp"
#include "project/project.hpp"
#include "project/publish.hpp"
#include "project/submodules.hpp"

using namespace peertype;
using peertype::testing::GitFixture;

namespace {

const doc::ClientInfo me{QByteArray(32, 'm'), QStringLiteral("Me"), QStringLiteral("me@x"), 1};
const typst::WorldOptions offline{false, {}, false};
const git::Signature scribe{QStringLiteral("Scribe"), QStringLiteral("scribe@x")};

QString read(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()) : QString();
}

// A book (the fixture's repository) with a shared repository as its submodule at common/,
// added by a relative URL, as the meditation books have their template.
class SubmoduleTest : public GitFixture {
  protected:
    QString common;        // the shared repository's remote (bare)
    QByteArray commonBase; // its commit the book points at
    QByteArray bookBase;

    void SetUp() override {
        GitFixture::SetUp();
        qputenv("GIT_ALLOW_PROTOCOL", "file"); // local submodule URLs, as in these tests
        common = temporary.filePath(QStringLiteral("common.git"));
        git(temporary.path(),
            {QStringLiteral("init"), QStringLiteral("-q"), QStringLiteral("--bare"),
             QStringLiteral("-b"), QStringLiteral("main"), common});
        const QString writer = cloneOf(common, QStringLiteral("common-writer"));
        commonBase = commitFiles(writer, {{"book.typ", "#let title = [Book]\n"}});
        git(writer, {QStringLiteral("push"), QStringLiteral("-q"), QStringLiteral("origin"),
                     QStringLiteral("main")});
        commitFiles(clone, {{"main.typ", "#import \"common/book.typ\": *\nText.\n"}});
        git(clone, {QStringLiteral("submodule"), QStringLiteral("add"), QStringLiteral("-q"),
                    QStringLiteral("../common.git"), QStringLiteral("common")});
        bookBase = commitFiles(clone, {});
        git(clone, {QStringLiteral("push"), QStringLiteral("-q"), QStringLiteral("origin"),
                    QStringLiteral("main")});
    }
    void TearDown() override { qunsetenv("GIT_ALLOW_PROTOCOL"); }

    QString cloneOf(const QString &url, const QString &name) {
        const QString folder = temporary.filePath(name);
        git(temporary.path(), {QStringLiteral("clone"), QStringLiteral("-q"), url, folder});
        git(folder, {QStringLiteral("config"), QStringLiteral("user.name"), name});
        git(folder, {QStringLiteral("config"), QStringLiteral("user.email"), name + "@x"});
        return folder;
    }
    project::Target book() const {
        project::Target target{git::Repository(clone),   {},       QStringLiteral("main"),
                               QStringLiteral("origin"), bookBase, {}};
        target.baseTexts = project::textsAt(target, bookBase);
        return target;
    }
    doc::Stage edit(const char *who, const QString &common) const {
        doc::Texts texts = book().baseTexts;
        texts[QStringLiteral("common/book.typ")] = common;
        return {{QString::fromUtf8(who), QString::fromUtf8(who) + "@x", {}}, texts};
    }
};

} // namespace

TEST_F(SubmoduleTest, ItsFilesAreTheProjectsAndUnchangedTheyAreNobodysEdits) {
    project::Project project(offline);
    project.open(clone, me);
    ASSERT_EQ(project.submodules().size(), 1U);
    EXPECT_EQ(project.submodules()[0].path, QStringLiteral("common"));
    EXPECT_EQ(project.doc().texts().at(QStringLiteral("common/book.typ")),
              QStringLiteral("#let title = [Book]\n"));
    EXPECT_TRUE(doc::differences(project.origin().texts, project.doc().texts()).empty());
    EXPECT_FALSE(project.unsaved());
    EXPECT_TRUE(project.missingSubmodules().isEmpty());
    EXPECT_TRUE(project.sessionKey().endsWith("|common@" + commonBase));
}

TEST_F(SubmoduleTest, TheProjectsCommitsKeepTheGitlinkAndNotItsFiles) {
    const project::Target target = book();
    doc::Texts texts = target.baseTexts;
    texts[QStringLiteral("common/book.typ")] = QStringLiteral("changed");
    const git::Repository repository(clone);
    const QByteArray tip = repository.commit(
        {project::treeWithTexts(target, texts), {bookBase}, QStringLiteral("x"), scribe, scribe});
    const git::TreeFiles files = repository.files(tip);
    ASSERT_TRUE(files.contains(QStringLiteral("common")));
    EXPECT_EQ(files.at(QStringLiteral("common")).mode, QStringLiteral("160000"));
    EXPECT_EQ(files.at(QStringLiteral("common")).blob, commonBase);
    EXPECT_FALSE(files.contains(QStringLiteral("common/book.typ")));
}

TEST_F(SubmoduleTest, EditsInsideArePushedThereAndTheGitlinkFollows) {
    const auto submodules = project::submodulesIn(git::Repository(clone).files(bookBase));
    const std::vector<doc::Stage> stages{edit("Ana", QStringLiteral("#let title = [Ana's]\n"))};
    const project::SubmodulePush pushed =
        project::pushSubmodules(clone, submodules, stages, scribe);
    ASSERT_TRUE(pushed.error.isEmpty()) << pushed.error.toStdString();
    const QByteArray tip = pushed.gitlinks.at(QStringLiteral("common"));
    EXPECT_EQ(git::Repository(common).resolve(QStringLiteral("refs/heads/main")), tip);
    EXPECT_EQ(git::Repository(common).log(QString::fromLatin1(tip), 1).front().author.name,
              QStringLiteral("Ana"));
    const git::Repository inside(QDir(clone).filePath(QStringLiteral("common")));
    EXPECT_EQ(inside.resolve(QStringLiteral("HEAD")), tip) << "the checkout follows";
    project::Target target = book();
    target.gitlinks = pushed.gitlinks;
    const QByteArray bookTip = project::commitStages(target, stages, scribe);
    EXPECT_EQ(git::Repository(clone).files(bookTip).at(QStringLiteral("common")).blob, tip);
    const auto diffs = project::commitDiff(git::Repository(clone), {}, bookBase, bookTip);
    ASSERT_EQ(diffs.size(), 1U);
    EXPECT_TRUE(diffs[0].submodule);
}

// The meditation books' case: the submodule's origin is a working folder with main checked
// out, which git will not move. The edit is committed in the book's copy only, with a note.
TEST_F(SubmoduleTest, AnOriginWithTheBranchCheckedOutKeepsTheCommitHere) {
    const QString working = cloneOf(common, QStringLiteral("common-working"));
    git(clone + QStringLiteral("/common"),
        {QStringLiteral("remote"), QStringLiteral("set-url"), QStringLiteral("origin"), working});
    const project::SubmodulePush pushed = project::pushSubmodules(
        clone, project::submodulesIn(git::Repository(clone).files(bookBase)),
        {edit("Ana", QStringLiteral("#let title = [Kept]\n"))}, scribe);
    EXPECT_TRUE(pushed.error.isEmpty()) << pushed.error.toStdString();
    ASSERT_EQ(pushed.gitlinks.size(), 1U);
    const QByteArray tip = pushed.gitlinks.at(QStringLiteral("common"));
    EXPECT_EQ(git::Repository(clone + QStringLiteral("/common")).resolve(QStringLiteral("HEAD")), tip);
    EXPECT_EQ(git::Repository(working).resolve(QStringLiteral("main")), commonBase) << "left alone";
    ASSERT_EQ(pushed.notes.size(), 1);
    EXPECT_TRUE(pushed.notes.front().startsWith(QStringLiteral("common: committed in this project's copy only")))
        << pushed.notes.front().toStdString();
}

TEST_F(SubmoduleTest, ASubmoduleThatMovedOnItsRemoteIsNotOverwritten) {
    const QString other = cloneOf(common, QStringLiteral("other"));
    commitFiles(other, {{"book.typ", "someone else's\n"}});
    git(other, {QStringLiteral("push"), QStringLiteral("-q"), QStringLiteral("origin"),
                QStringLiteral("main")});
    const auto submodules = project::submodulesIn(git::Repository(clone).files(bookBase));
    const project::SubmodulePush pushed =
        project::pushSubmodules(clone, submodules, {edit("Ana", QStringLiteral("mine\n"))}, scribe);
    EXPECT_FALSE(pushed.error.isEmpty());
    EXPECT_TRUE(pushed.gitlinks.empty());
}

TEST_F(SubmoduleTest, UntouchedSubmodulesAreLeftAlone) {
    const auto submodules = project::submodulesIn(git::Repository(clone).files(bookBase));
    doc::Stage stage = edit("Ana", QStringLiteral("#let title = [Book]\n")); // as it was
    stage.texts[QStringLiteral("main.typ")] = QStringLiteral("Only the book changed.\n");
    const project::SubmodulePush pushed =
        project::pushSubmodules(clone, submodules, {stage}, scribe);
    EXPECT_TRUE(pushed.error.isEmpty());
    EXPECT_TRUE(pushed.gitlinks.empty());
    EXPECT_EQ(git::Repository(common).resolve(QStringLiteral("refs/heads/main")), commonBase);
}

TEST_F(SubmoduleTest, ACloneBringsItsSubmodulesAndAMissingOneIsReported) {
    const QString copy = temporary.filePath(QStringLiteral("copy"));
    git::Repository::clone(remote, copy);
    EXPECT_EQ(read(copy + QStringLiteral("/common/book.typ")),
              QStringLiteral("#let title = [Book]\n"));
    const QString bare = temporary.filePath(QStringLiteral("bare"));
    git(temporary.path(), {QStringLiteral("clone"), QStringLiteral("-q"), remote, bare});
    project::Project project(offline);
    project.open(bare, me);
    EXPECT_EQ(project.missingSubmodules(), QStringList{QStringLiteral("common")});
    EXPECT_TRUE(project.sessionKey().endsWith("|common@missing"));
    EXPECT_FALSE(project.doc().texts().contains(QStringLiteral("common/book.typ")));
}
