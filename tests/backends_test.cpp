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
const QByteArray article = "\\documentclass{article}\n\\begin{document}\nHi\n\\end{document}\n";

void write(const QTemporaryDir &folder, const QString &name, const QByteArray &content) {
    QFile file(folder.filePath(name));
    ASSERT_TRUE(file.open(QIODevice::WriteOnly | QIODevice::Truncate));
    file.write(content);
}

} // namespace

TEST(Backends, ComeFromTheMainFilesName) {
    EXPECT_EQ(project::backendOf(QStringLiteral("main.typ")), Backend::Typst);
    EXPECT_EQ(project::backendOf(QStringLiteral("ch/one.typ")), Backend::Typst);
    EXPECT_EQ(project::backendOf(QStringLiteral("thesis/main.tex")), Backend::LaTeX);
    EXPECT_EQ(project::backendOf(QStringLiteral("refs.bib")), Backend::None);
    EXPECT_EQ(project::backendOf(QStringLiteral("typ")), Backend::None);
    EXPECT_EQ(project::languageOf(Backend::Typst).id(), QStringLiteral("typst"));
    EXPECT_EQ(project::languageOf(Backend::LaTeX).id(), QStringLiteral("latex"));
    EXPECT_EQ(project::languageOf(Backend::None).id(), QStringLiteral("plain"));
}

TEST(Backends, TypstAnswersEverythingAndNoneNothing) {
    EXPECT_EQ(project::capabilitiesOf(Backend::Typst),
              (project::Capabilities{true, true, true, true}));
    EXPECT_EQ(project::capabilitiesOf(Backend::None), project::Capabilities{});
}

TEST(Backends, AMainLaTeXFileHasADocumentClass) {
    EXPECT_TRUE(project::isMainCandidate(QStringLiteral("a.tex"), QString::fromUtf8(article)));
    EXPECT_TRUE(project::isMainCandidate(
        QStringLiteral("a.tex"), QStringLiteral("%!TEX\n  \\documentclass[a4paper]{book}")));
    EXPECT_FALSE(project::isMainCandidate(QStringLiteral("chapter.tex"),
                                          QStringLiteral("\\section{One}\n")));
    EXPECT_FALSE(project::isMainCandidate(QStringLiteral("a.tex"),
                                          QStringLiteral("% \\documentclass{article}\n")));
    EXPECT_FALSE(project::isMainCandidate(QStringLiteral("a.sty"), QString::fromUtf8(article)));
}

TEST(Backends, LaTeXAnswersNothingYet) {
    EXPECT_EQ(project::capabilitiesOf(Backend::LaTeX), project::Capabilities{});
}

TEST(Backends, LaTeXSaysThisBuildCannotCompileIt) {
    const auto world = project::worldFactory(Backend::LaTeX, offline)();
    world->setText(QStringLiteral("main.tex"), QString::fromUtf8(article));
    EXPECT_THROW((void)world->compile(), document::EngineError);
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

TEST(Project, PrefersTypstAndTakesALaTeXMainFileWhenThereIsNone) {
    QTemporaryDir folder;
    write(folder, QStringLiteral("main.tex"), article);
    write(folder, QStringLiteral("chapter.tex"), "\\section{One}\n");
    project::Project project(offline);
    QSignalSpy failed(&project.compiler(), &document::Compiler::engineFailed);
    project.open(folder.path(), me);
    EXPECT_EQ(project.mainFile(), QStringLiteral("main.tex"));
    EXPECT_EQ(project.documentLanguage().id(), QStringLiteral("latex"));
    EXPECT_FALSE(project.capabilities().completion);
    ASSERT_TRUE(failed.wait(20000));
    EXPECT_TRUE(failed.takeFirst().at(0).toString().contains(QStringLiteral("LaTeX")));
    project.setMainFile(QStringLiteral("chapter.tex")); // not a document: ignored
    EXPECT_EQ(project.mainFile(), QStringLiteral("main.tex"));
    write(folder, QStringLiteral("main.typ"), "Hi");
    project.open(folder.path(), me, QStringLiteral("missing.typ"));
    EXPECT_EQ(project.mainFile(), QStringLiteral("main.typ"));
}

TEST(Project, SwitchesEngineWithTheMainFilesLanguage) {
    QTemporaryDir folder;
    write(folder, QStringLiteral("main.typ"), "Hello");
    write(folder, QStringLiteral("paper.tex"), article);
    project::Project project(offline);
    QSignalSpy compiled(&project.compiler(), &document::Compiler::compiled);
    QSignalSpy failed(&project.compiler(), &document::Compiler::engineFailed);
    project.open(folder.path(), me);
    ASSERT_TRUE(compiled.wait(20000));
    project.setMainFile(QStringLiteral("paper.tex"));
    EXPECT_EQ(project.mainFile(), QStringLiteral("paper.tex"));
    ASSERT_TRUE(failed.wait(20000));
    // Back to Typst: a new Typst world, given the files again, compiles.
    compiled.clear();
    project.setMainFile(QStringLiteral("main.typ"));
    ASSERT_TRUE(compiled.wait(20000));
    const auto result =
        compiled.takeFirst().at(0).value<std::shared_ptr<document::CompiledDocument>>();
    EXPECT_EQ(result->mainFile(), QStringLiteral("main.typ"));
    EXPECT_FALSE(result->failed());
    EXPECT_EQ(result->pages().size(), 1U);
}
