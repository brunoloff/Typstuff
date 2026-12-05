#include "session/identity.hpp"
#include "ui/page_carets.hpp"

#include <QCoreApplication>
#include <QGuiApplication>
#include <QSignalSpy>
#include <QTemporaryDir>

#include <gtest/gtest.h>

using namespace typstuff;

namespace {

// A project with no files and a session never started: only this device's cursor shows.
class PageCaretsTest : public ::testing::Test {
  protected:
    QTemporaryDir data;
    project::Project project{typst::WorldOptions{false, {}, false}};
    session::LiveSession session{project, session::loadDeviceKeys(data.path())};
    ui::PageCarets carets{session};

    static std::shared_ptr<document::CompiledDocument> compiled(const QString &text) {
        typst::World world({false, {}, false});
        world.setText(QStringLiteral("main.typ"), text);
        return world.compile();
    }

    // Lets the refresh that changes schedule run: they are placed once per turn of the loop.
    static void settle() { QCoreApplication::processEvents(); }
};

} // namespace

TEST_F(PageCaretsTest, PlacesMyCursorOnThePages) {
    carets.setCursor(QStringLiteral("main.typ"), 2, 2);
    settle();
    EXPECT_TRUE(carets.carets().isEmpty()); // nothing compiled yet
    carets.setResult(compiled(QStringLiteral("Hello")));
    settle();
    ASSERT_EQ(carets.carets().size(), 1);
    const QVariantMap caret = carets.carets().front().toMap();
    EXPECT_TRUE(caret.value(QStringLiteral("mine")).toBool());
    EXPECT_TRUE(caret.value(QStringLiteral("exact")).toBool());
    EXPECT_EQ(caret.value(QStringLiteral("page")).toInt(), 0);
    EXPECT_GT(caret.value(QStringLiteral("height")).toDouble(), 0);
}

// Typing outruns the compile: placed by the pages' older text, the cursor just after the keys
// stays at the end of the paragraph they show, not at the next paragraph's start.
TEST_F(PageCaretsTest, ACursorAheadOfTheCompileStaysAtTheEndOfWhatShows) {
    const QString compiledText = QStringLiteral("End.\n\nNext paragraph.");
    const QString now = QStringLiteral("End.abc\n\nNext paragraph.");
    const std::shared_ptr<document::CompiledDocument> result = compiled(compiledText);
    carets.setResult(result);
    carets.setTextSource([&now](const QString &path) -> std::optional<QString> {
        return path == QStringLiteral("main.typ") ? std::optional(now) : std::nullopt;
    });
    carets.setCursor(QStringLiteral("main.typ"), 7, 7); // after "abc"
    settle();
    ASSERT_EQ(carets.carets().size(), 1);
    const QVariantMap mine = carets.carets().front().toMap();
    const document::Caret end = result->carets(QStringLiteral("main.typ"), 4).front();
    EXPECT_EQ(mine.value(QStringLiteral("page")).toInt(), static_cast<int>(end.page));
    EXPECT_DOUBLE_EQ(mine.value(QStringLiteral("top")).toDouble(), end.top);
    EXPECT_DOUBLE_EQ(mine.value(QStringLiteral("x")).toDouble(), end.x);
}

// The other way: a click on pages compiled before the latest typing finds the place in the
// text as it is now (here, three characters further on).
TEST_F(PageCaretsTest, APointOnOldPagesIsAPlaceInTheTextNow) {
    const QString compiledText = QStringLiteral("End.\n\nNext paragraph.");
    const QString now = QStringLiteral("End.abc\n\nNext paragraph.");
    const std::shared_ptr<document::CompiledDocument> result = compiled(compiledText);
    carets.setResult(result);
    carets.setTextSource([&now](const QString &path) -> std::optional<QString> {
        return path == QStringLiteral("main.typ") ? std::optional(now) : std::nullopt;
    });
    const qsizetype next = compiledText.indexOf(QStringLiteral("Next"));
    const document::Caret on = result->carets(QStringLiteral("main.typ"), next + 1).front();
    const QVariantMap found = carets.positionAt(static_cast<int>(on.page), on.x - 0.5, on.top + on.height / 2);
    EXPECT_EQ(found.value(QStringLiteral("position")).toInt(), now.indexOf(QStringLiteral("Next")) + 1);
}

TEST_F(PageCaretsTest, CodeShowsAtTheNearestTextAndAPastCommitShowsNone) {
    carets.setResult(compiled(QStringLiteral("Hello #let x = 1")));
    settle();
    carets.setCursor(QStringLiteral("main.typ"), 9, 9); // in `let`
    settle();
    ASSERT_EQ(carets.carets().size(), 1);
    EXPECT_FALSE(carets.carets().front().toMap().value(QStringLiteral("exact")).toBool());
    carets.setResult(nullptr);
    settle();
    EXPECT_TRUE(carets.carets().isEmpty());
}

TEST_F(PageCaretsTest, OtherFilesAndBadPositionsShowNothing) {
    carets.setResult(compiled(QStringLiteral("Hello")));
    settle();
    carets.setCursor(QStringLiteral("other.typ"), 0, 0);
    settle();
    EXPECT_TRUE(carets.carets().isEmpty());
    carets.setCursor(QStringLiteral("main.typ"), -1, -1);
    settle();
    EXPECT_TRUE(carets.carets().isEmpty());
}

TEST_F(PageCaretsTest, ASelectionIsDrawnAndPointsFindTheSource) {
    carets.setResult(compiled(QStringLiteral("Hello world")));
    settle();
    carets.setCursor(QStringLiteral("main.typ"), 5, 0); // "Hello" selected backwards
    settle();
    ASSERT_EQ(carets.selections().size(), 1);
    const QVariantMap area = carets.selections().front().toMap();
    EXPECT_TRUE(area.value(QStringLiteral("mine")).toBool());
    EXPECT_GT(area.value(QStringLiteral("width")).toDouble(), 0);
    const QVariantMap found = carets.positionAt(0, area.value(QStringLiteral("x")).toDouble() + 0.5,
                                                area.value(QStringLiteral("y")).toDouble() + 2);
    EXPECT_EQ(found.value(QStringLiteral("path")).toString(), QStringLiteral("main.typ"));
    EXPECT_EQ(found.value(QStringLiteral("position")).toInt(), 0);
    EXPECT_TRUE(carets.positionAt(4, 0, 0).isEmpty());
    carets.setCursor(QStringLiteral("main.typ"), 5, 5);
    settle();
    EXPECT_TRUE(carets.selections().isEmpty());
}

TEST_F(PageCaretsTest, FindsTheEquationAroundAPosition) {
    carets.setResult(compiled(QStringLiteral("Let $x + 1$ be")));
    settle();
    const QVariantMap found = carets.equationAt(QStringLiteral("main.typ"), 6);
    EXPECT_EQ(found.value(QStringLiteral("start")).toInt(), 4);
    EXPECT_EQ(found.value(QStringLiteral("end")).toInt(), 11);
    EXPECT_FALSE(found.value(QStringLiteral("block")).toBool());
    EXPECT_TRUE(carets.equationAt(QStringLiteral("main.typ"), 1).isEmpty());
    // Typed right before the closing $ since that compile: inside the formula, as the lens
    // shows it.
    const QString now = QStringLiteral("Let $x + 1+q$ be");
    carets.setTextSource([&now](const QString &path) -> std::optional<QString> {
        return path == QStringLiteral("main.typ") ? std::optional(now) : std::nullopt;
    });
    const QVariantMap ahead = carets.equationAt(QStringLiteral("main.typ"), 6);
    EXPECT_EQ(ahead.value(QStringLiteral("end")).toInt(), 13);
    EXPECT_EQ(ahead.value(QStringLiteral("innerStart")).toInt(), 5);
    EXPECT_EQ(ahead.value(QStringLiteral("innerEnd")).toInt(), 12) << "the typed +q inside";
    carets.setResult(nullptr);
    settle();
    EXPECT_TRUE(carets.equationAt(QStringLiteral("main.typ"), 6).isEmpty());
}

TEST_F(PageCaretsTest, FindsTheLinkAroundAPosition) {
    const QString text =
        QStringLiteral("See #link(\"https://a.b\")[the docs] and #link(<x>)[X].\n<x>");
    carets.setResult(compiled(text));
    const QVariantMap found =
        carets.linkAt(QStringLiteral("main.typ"), text.indexOf(QStringLiteral("docs")));
    EXPECT_EQ(found.value(QStringLiteral("start")).toInt(), 4);
    const auto part = [&](const char *from, const char *to) {
        const int a = found.value(QString::fromLatin1(from)).toInt();
        return text.mid(a, found.value(QString::fromLatin1(to)).toInt() - a);
    };
    EXPECT_EQ(part("targetStart", "targetEnd"), QStringLiteral("\"https://a.b\""));
    EXPECT_EQ(part("bodyStart", "bodyEnd"), QStringLiteral("the docs"));
    const QVariantMap label =
        carets.linkAt(QStringLiteral("main.typ"), text.indexOf(QStringLiteral("X]")));
    EXPECT_FALSE(label.isEmpty());
    EXPECT_TRUE(carets.linkAt(QStringLiteral("main.typ"), 1).isEmpty());
    carets.setResult(nullptr);
    EXPECT_TRUE(carets.linkAt(QStringLiteral("main.typ"), 9).isEmpty());
}

TEST_F(PageCaretsTest, FindsWhereALabelPoints) {
    const QString text = QStringLiteral("See #link(<x>)[it].\n\n= Intro <x>\n");
    carets.setResult(compiled(text));
    const QVariantMap found = carets.labelPlace(QStringLiteral("x"));
    EXPECT_EQ(found.value(QStringLiteral("path")).toString(), QStringLiteral("main.typ"));
    EXPECT_EQ(found.value(QStringLiteral("position")).toInt(),
              text.indexOf(QStringLiteral("Intro")));
    EXPECT_TRUE(carets.labelPlace(QStringLiteral("none")).isEmpty());
    carets.setResult(nullptr);
    EXPECT_TRUE(carets.labelPlace(QStringLiteral("x")).isEmpty());
}

TEST_F(PageCaretsTest, TextOnSeveralPagesIsPlacedOnTheNearest) {
    // A page header shows the same text on every page.
    const QString text = QStringLiteral("#set page(header: [Head])\nOne\n#pagebreak()\nTwo\n");
    carets.setResult(compiled(text));
    const int head = text.indexOf(QStringLiteral("Head")) + 1;
    EXPECT_EQ(
        carets.caretNear(QStringLiteral("main.typ"), head, 1).value(QStringLiteral("page")).toInt(),
        1);
    EXPECT_EQ(
        carets.caretNear(QStringLiteral("main.typ"), head, 0).value(QStringLiteral("page")).toInt(),
        0);
    EXPECT_EQ(
        carets.caretAt(QStringLiteral("main.typ"), head).value(QStringLiteral("page")).toInt(), 0);
    EXPECT_GT(carets.pageHeight(1), 100.0);
    EXPECT_EQ(carets.pageHeight(2), 0.0);
    EXPECT_EQ(carets.pageHeight(-1), 0.0);
}

// A beamer frame's text on its step pages, and only the nearest text's place on the title page.
TEST(ChosenCaret, WhereTheTextIsDrawnComesFirst) {
    const std::vector<document::Caret> found{
        {0, 200, 120, 10, false}, {4, 37, 120, 10, true}, {5, 37, 120, 10, true}};
    EXPECT_EQ(ui::chosenCaret(found, -1).page, 4U);
    EXPECT_EQ(ui::chosenCaret(found, 0).page, 4U);
    EXPECT_EQ(ui::chosenCaret(found, 5).page, 5U);
    EXPECT_EQ(ui::chosenCaret({{2, 0, 0, 1, false}, {1, 0, 0, 1, false}}, 1).page, 1U);
    EXPECT_EQ(ui::drawnCarets(found).size(), 2U);
    EXPECT_EQ(ui::drawnCarets({{0, 1, 1, 1, false}}).size(), 1U);
}

TEST_F(PageCaretsTest, ReportsWhereARangeShows) {
    carets.setResult(compiled(QStringLiteral("Let $x + 1$ be")));
    settle();
    const QVariantList areas = carets.areasOf(QStringLiteral("main.typ"), 4, 11);
    ASSERT_EQ(areas.size(), 1);
    EXPECT_EQ(areas.front().toMap().value(QStringLiteral("page")).toInt(), 0);
    EXPECT_TRUE(carets.areasOf(QStringLiteral("main.typ"), 4, 4).isEmpty());
}

TEST_F(PageCaretsTest, ChangesInOneTurnArePlacedOnce) {
    QSignalSpy changed(&carets, &ui::PageCarets::caretsChanged);
    carets.setResult(compiled(QStringLiteral("Hello world")));
    carets.setCursor(QStringLiteral("main.typ"), 1, 1);
    carets.setCursor(QStringLiteral("main.typ"), 2, 1);
    carets.setCursor(QStringLiteral("main.typ"), 3, 3);
    EXPECT_EQ(changed.count(), 0); // not yet: the turn is not over
    settle();
    EXPECT_EQ(changed.count(), 1);
    EXPECT_EQ(carets.carets().size(), 1);
    EXPECT_TRUE(carets.selections().isEmpty()); // only the last cursor counts
}

TEST_F(PageCaretsTest, PlacesAnyPosition) {
    carets.setResult(compiled(QStringLiteral("Hello world")));
    settle();
    const QVariantMap first = carets.caretAt(QStringLiteral("main.typ"), 1);
    const QVariantMap later = carets.caretAt(QStringLiteral("main.typ"), 4);
    EXPECT_EQ(first.value(QStringLiteral("page")).toInt(), 0);
    EXPECT_LT(first.value(QStringLiteral("x")).toDouble(),
              later.value(QStringLiteral("x")).toDouble());
    EXPECT_TRUE(carets.caretAt(QStringLiteral("main.typ"), 99).isEmpty());
    EXPECT_TRUE(carets.caretAt(QStringLiteral("other.typ"), 0).isEmpty());
}

int main(int argc, char **argv) {
    QGuiApplication application(argc, argv); // text layout needs fonts
    ::testing::InitGoogleTest(&argc, argv);
    return RUN_ALL_TESTS();
}
