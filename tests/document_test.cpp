#include "document/compiler.hpp"
#include "document/unavailable_world.hpp"

#include <QCoreApplication>
#include <QSignalSpy>
#include <QTest>

#include <gtest/gtest.h>

#include <atomic>

using namespace typstuff::document;

namespace {

// A compile of a fake engine: one page per file it was given, and the diagnostics it is told.
class FakeDocument final : public CompiledDocument {
  public:
    FakeDocument(std::size_t pages, std::vector<Diagnostic> diagnostics)
        : pages_(pages), diagnostics_(std::move(diagnostics)) {}
    const std::vector<PageInfo> &pages() const override { return pages_; }
    const std::vector<Diagnostic> &diagnostics() const override { return diagnostics_; }
    bool uses(const QString &) const override { return false; }
    std::optional<QString> sourceText(const QString &) const override { return std::nullopt; }
    QImage render(std::size_t, float) const override { return {}; }
    std::vector<Caret> carets(const QString &, qsizetype) const override { return {}; }
    std::vector<Area> selection(const QString &, qsizetype, qsizetype) const override { return {}; }
    std::optional<PagePosition> positionAt(std::size_t, double, double) const override {
        return std::nullopt;
    }
    std::optional<int> pageAt(const QString &, qsizetype) const override { return std::nullopt; }

  private:
    std::vector<PageInfo> pages_;
    std::vector<Diagnostic> diagnostics_;
};

// A fake engine's world: remembers how many files it holds; worlds counts those made. A
// broken one cannot compile at all.
class FakeWorld final : public DocumentWorld {
  public:
    explicit FakeWorld(std::atomic<int> &worlds, bool broken = false) : broken_(broken) {
        ++worlds;
    }
    void setMain(const QString &) override {}
    void setText(const QString &, const QString &) override { ++files_; }
    void edit(const QString &, qsizetype, qsizetype, const QString &) override {}
    void setBytes(const QString &, const QByteArray &) override { ++files_; }
    void remove(const QString &) override { --files_; }
    std::shared_ptr<CompiledDocument> compile() override {
        if (broken_)
            throw EngineError("No main file");
        return std::make_shared<FakeDocument>(files_, std::vector<Diagnostic>());
    }
    std::optional<QByteArray> pdf(const CompiledDocument &) override { return std::nullopt; }

  private:
    bool broken_;
    std::size_t files_{0};
};

WorldFactory fakeWorlds(std::atomic<int> &worlds) {
    return [&worlds] { return std::make_unique<FakeWorld>(worlds); };
}

std::shared_ptr<CompiledDocument> next(QSignalSpy &compiled) {
    if (compiled.isEmpty() && !compiled.wait(5000))
        return nullptr;
    return compiled.takeFirst().at(0).value<std::shared_ptr<CompiledDocument>>();
}

} // namespace

TEST(Compiler, CompilesAnyEnginesWorld) {
    std::atomic<int> worlds{0};
    Compiler compiler(fakeWorlds(worlds));
    QSignalSpy compiled(&compiler, &Compiler::compiled);
    compiler.setMain(QStringLiteral("main.x"));
    compiler.setText(QStringLiteral("main.x"), QStringLiteral("one"));
    compiler.setBytes(QStringLiteral("logo.png"), "png");
    compiler.requestCompile();
    const auto result = next(compiled);
    ASSERT_NE(result, nullptr);
    EXPECT_EQ(result->pages().size(), 2U);
    EXPECT_EQ(result->mainFile(), QStringLiteral("main.x"));
    EXPECT_EQ(worlds, 1);
}

TEST(Compiler, StartsAnotherEnginesWorldWithNoFiles) {
    std::atomic<int> worlds{0};
    Compiler compiler(fakeWorlds(worlds));
    QSignalSpy compiled(&compiler, &Compiler::compiled);
    compiler.setText(QStringLiteral("main.x"), QStringLiteral("one"));
    compiler.setEngine(fakeWorlds(worlds));
    compiler.requestCompile();
    const auto result = next(compiled);
    ASSERT_NE(result, nullptr);
    EXPECT_TRUE(result->pages().empty()); // the first world's file is not the second's
    EXPECT_EQ(worlds, 2);
    bool hadLatest = true;
    compiler.setEngine(fakeWorlds(worlds));
    compiler.withWorld(
        [](DocumentWorld &, const CompiledDocument *latest) { return latest; },
        [&hadLatest](const CompiledDocument *latest) { hadLatest = latest != nullptr; });
    ASSERT_TRUE(QTest::qWaitFor([&worlds] { return worlds == 3; }, 5000));
    EXPECT_TRUE(QTest::qWaitFor([&hadLatest] { return !hadLatest; }, 5000));
}

TEST(Compiler, SaysWhyItsEngineCannotCompile) {
    std::atomic<int> worlds{0};
    Compiler compiler([&worlds] { return std::make_unique<FakeWorld>(worlds, true); });
    QSignalSpy compiled(&compiler, &Compiler::compiled);
    QSignalSpy failed(&compiler, &Compiler::engineFailed);
    compiler.requestCompile();
    ASSERT_TRUE(failed.wait(5000));
    EXPECT_EQ(failed.takeFirst().at(0).toString(), QStringLiteral("No main file"));
    EXPECT_TRUE(compiled.isEmpty());
}

TEST(Compiler, SaysWhyAnUnavailableEngineCannotCompile) {
    Compiler compiler([] { return std::make_unique<UnavailableWorld>(QStringLiteral("No TeX")); });
    QSignalSpy failed(&compiler, &Compiler::engineFailed);
    compiler.setText(QStringLiteral("main.tex"), QStringLiteral("\\documentclass{article}"));
    compiler.requestCompile();
    ASSERT_TRUE(failed.wait(5000));
    EXPECT_EQ(failed.takeFirst().at(0).toString(), QStringLiteral("No TeX"));
}

TEST(CompiledDocument, FailsOnErrorsAndAnswersNothingOptional) {
    const FakeDocument warned(1, {{false, QStringLiteral("warning"), {}, {}, 0, 0}});
    EXPECT_FALSE(warned.failed());
    const FakeDocument broken(0, {{true, QStringLiteral("error"), {}, {}, 0, 0}});
    EXPECT_TRUE(broken.failed());
    EXPECT_TRUE(broken.marked().empty());
    EXPECT_FALSE(broken.equationAt(QStringLiteral("a"), 0));
    EXPECT_FALSE(broken.linkAt(QStringLiteral("a"), 0));
    EXPECT_FALSE(broken.labelPlace(QStringLiteral("a")));
    std::atomic<int> worlds{0};
    FakeWorld world(worlds);
    EXPECT_FALSE(world.jumpFromClick(broken, 0, 0, 0));
    EXPECT_TRUE(world.complete(&broken, QStringLiteral("a"), 0, true).items.empty());
    EXPECT_FALSE(world.definition(&broken, QStringLiteral("a"), 0));
    EXPECT_TRUE(world.labels(&broken).empty());
    EXPECT_TRUE(world.compileNote().isEmpty());
    EXPECT_FALSE(world.lateDiagnostics(broken));
}

// A slow engine's world: its compiles say so, and its warnings come once nothing else is asked.
class SlowWorld final : public DocumentWorld {
  public:
    void setMain(const QString &) override {}
    void setText(const QString &, const QString &) override {}
    void edit(const QString &, qsizetype, qsizetype, const QString &) override {}
    void setBytes(const QString &, const QByteArray &) override {}
    void remove(const QString &) override {}
    std::shared_ptr<CompiledDocument> compile() override {
        return std::make_shared<FakeDocument>(1, std::vector<Diagnostic>());
    }
    std::optional<QByteArray> pdf(const CompiledDocument &) override { return std::nullopt; }
    QString compileNote() const override { return QStringLiteral("Building everything"); }
    std::optional<std::vector<Diagnostic>> lateDiagnostics(const CompiledDocument &) override {
        return std::vector<Diagnostic>{{false, QStringLiteral("late"), {}, {}, 0, 0}};
    }
};

TEST(Compiler, SaysASlowCompileAndBringsTheLateDiagnostics) {
    Compiler compiler([] { return std::make_unique<SlowWorld>(); });
    QSignalSpy slow(&compiler, &Compiler::slowCompile);
    QSignalSpy compiled(&compiler, &Compiler::compiled);
    QSignalSpy late(&compiler, &Compiler::lateDiagnostics);
    compiler.requestCompile();
    ASSERT_TRUE(late.wait(5000));
    ASSERT_EQ(slow.size(), 1);
    EXPECT_EQ(slow.takeFirst().at(0).toString(), QStringLiteral("Building everything"));
    ASSERT_EQ(compiled.size(), 1);
    const auto args = late.takeFirst();
    EXPECT_EQ(args.at(0).value<std::shared_ptr<CompiledDocument>>(),
              compiled.takeFirst().at(0).value<std::shared_ptr<CompiledDocument>>());
    const auto diagnostics = args.at(1).value<std::vector<Diagnostic>>();
    ASSERT_EQ(diagnostics.size(), 1U);
    EXPECT_EQ(diagnostics.front().message, QStringLiteral("late"));
}

TEST(Diagnostics, BoxWarningsAreTold) {
    const auto warning = [](const char *message) {
        return Diagnostic{false, QString::fromUtf8(message), {}, {}, 0, 0};
    };
    EXPECT_TRUE(isBoxWarning(warning("Overfull \\hbox (1.0pt too wide) in paragraph")));
    EXPECT_TRUE(isBoxWarning(warning("Underfull \\vbox (badness 10000) has occurred")));
    EXPECT_FALSE(isBoxWarning(warning("Citation `knuth' undefined")));
    EXPECT_FALSE(isBoxWarning(warning("Overfull \\hboxes everywhere")));
    Diagnostic error = warning("Overfull \\hbox (1.0pt too wide)");
    error.error = true;
    EXPECT_FALSE(isBoxWarning(error));
}

int main(int argc, char **argv) {
    QCoreApplication application(argc, argv);
    ::testing::InitGoogleTest(&argc, argv);
    return RUN_ALL_TESTS();
}
