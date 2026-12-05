#include "project/backends.hpp"
#include "project/project.hpp"

#include <QFile>
#include <QSignalSpy>
#include <QTemporaryDir>

#include <gtest/gtest.h>

using namespace typstuff;
using project::Backend;

namespace {

const doc::ClientInfo me{QByteArray(32, 'm'), QStringLiteral("Me"), QStringLiteral("me@x"), 1};
const typst::WorldOptions offline{false, {}, false};

void write(const QTemporaryDir &folder, const QString &name, const QByteArray &content) {
    QFile file(folder.filePath(name));
    ASSERT_TRUE(file.open(QIODevice::WriteOnly | QIODevice::Truncate));
    file.write(content);
}

} // namespace

TEST(Backends, ComeFromTheMainFilesName) {
    EXPECT_EQ(project::backendOf(QStringLiteral("main.typ")), Backend::Typst);
    EXPECT_EQ(project::backendOf(QStringLiteral("ch/one.typ")), Backend::Typst);
    EXPECT_EQ(project::backendOf(QStringLiteral("refs.bib")), Backend::None);
    EXPECT_EQ(project::backendOf(QStringLiteral("typ")), Backend::None);
    EXPECT_EQ(project::languageOf(Backend::Typst).id(), QStringLiteral("typst"));
    EXPECT_EQ(project::languageOf(Backend::None).id(), QStringLiteral("plain"));
}

TEST(Backends, TypstAnswersEverythingAndNoneNothing) {
    EXPECT_EQ(project::capabilitiesOf(Backend::Typst),
              (project::Capabilities{true, true, true, true}));
    EXPECT_EQ(project::capabilitiesOf(Backend::None), project::Capabilities{});
}

TEST(Backends, MakeAWorldThatCompiles) {
    const auto world = project::worldFactory(Backend::Typst, offline)();
    world->setText(QStringLiteral("main.typ"), QStringLiteral("Hi"));
    world->setMain(QStringLiteral("main.typ"));
    EXPECT_EQ(world->compile()->pages().size(), 1U);
}

TEST(Project, CompilesOnlyAFileThatCanBeTheDocument) {
    QTemporaryDir folder;
    write(folder, QStringLiteral("main.typ"), "Hello");
    write(folder, QStringLiteral("refs.bib"), "@book{a, title={A}}");
    project::Project project(offline);
    QSignalSpy compiled(&project.compiler(), &document::Compiler::compiled);
    project.open(folder.path(), me);
    EXPECT_TRUE(project.canBeMainFile(QStringLiteral("main.typ")));
    EXPECT_FALSE(project.canBeMainFile(QStringLiteral("refs.bib")));
    EXPECT_FALSE(project.canBeMainFile(QStringLiteral("missing.typ")));
    project.setMainFile(QStringLiteral("refs.bib")); // ignored
    EXPECT_EQ(project.mainFile(), QStringLiteral("main.typ"));
    EXPECT_EQ(project.documentLanguage().id(), QStringLiteral("typst"));
    EXPECT_TRUE(project.capabilities().completion);
    EXPECT_TRUE(project.inDocumentLanguage(QStringLiteral("ch/one.typ")));
    EXPECT_FALSE(project.inDocumentLanguage(QStringLiteral("refs.bib")));
    ASSERT_TRUE(compiled.wait(20000));
    const auto result =
        compiled.takeFirst().at(0).value<std::shared_ptr<document::CompiledDocument>>();
    EXPECT_EQ(result->mainFile(), QStringLiteral("main.typ"));
    EXPECT_FALSE(result->failed());
}
