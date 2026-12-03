// Bug reports: the Qt Quick Test skeleton made from a recording.
#include "report/repro_test.hpp"

#include <gtest/gtest.h>

using namespace typstuff::report;
using Kind = InputEvent::Kind;

namespace {

InputEvent key(Kind kind, qint64 ms, int code, const QString &text, int modifiers = 0) {
    InputEvent e;
    e.kind = kind;
    e.ms = ms;
    e.key = code;
    e.text = text;
    e.modifiers = modifiers;
    e.target = QStringLiteral("QQuickRootItem/EditorPane/ScrollView/TextArea");
    return e;
}

InputEvent mouse(Kind kind, qint64 ms, QPointF at) {
    InputEvent e;
    e.kind = kind;
    e.ms = ms;
    e.position = at;
    e.button = kind == Kind::MouseMove ? 0 : static_cast<int>(Qt::LeftButton);
    e.buttons = kind == Kind::MouseRelease ? 0 : static_cast<int>(Qt::LeftButton);
    return e;
}

InputEvent note(Kind kind, qint64 ms, const QString &detail) {
    InputEvent e;
    e.kind = kind;
    e.ms = ms;
    e.detail = detail;
    return e;
}

ReproInput input(std::vector<InputEvent> events) {
    ReproInput in;
    in.name = QStringLiteral("2026-12-02-171503");
    in.message = QStringLiteral("The cursor jumped.\nIt should stay; %1 literally.");
    in.project.texts = {{QStringLiteral("main.typ"), QStringLiteral("= A \"quoted\"\n")}};
    in.start = {QStringLiteral("main.typ"), 4, 2, QStringLiteral("page"), QSize(1400, 900)};
    in.end = {QStringLiteral("main.typ"), 6, 6, QStringLiteral("source"), QSize(1400, 900)};
    in.events = std::move(events);
    return in;
}

} // namespace

TEST(ReproTest, OpensTheStartingProjectWhereTheCursorWas) {
    const QString test = reproTest(input({}));
    EXPECT_TRUE(test.contains(QStringLiteral("AppCase {")));
    EXPECT_TRUE(test.contains(QStringLiteral("Workspace.settings.bugReports = false")));
    EXPECT_TRUE(test.contains(
        QStringLiteral(R"(openProject({"main.typ":"= A \"quoted\"\n"}, "main.typ"))")))
        << test.toStdString();
    EXPECT_TRUE(test.contains(QStringLiteral("win.width = 1400")));
    EXPECT_TRUE(test.contains(QStringLiteral("toPage()\n        editor.select(2, 4)")));
    EXPECT_TRUE(test.contains(
        QStringLiteral("//   The cursor jumped.\n//   It should stay; %1 literally.")));
    EXPECT_TRUE(test.contains(QStringLiteral("the cursor at 6 (from 6), on the source side")));
}

TEST(ReproTest, KeysBecomeClicksAndTypedCharacters) {
    const QString test = reproTest(input({
        key(Kind::KeyPress, 0, Qt::Key_A, QStringLiteral("a")),
        key(Kind::KeyRelease, 10, Qt::Key_A, QStringLiteral("a")),
        key(Kind::KeyPress, 20, Qt::Key_Down, {}, Qt::ShiftModifier | Qt::ControlModifier),
        key(Kind::KeyRelease, 30, Qt::Key_Down, {}, Qt::ShiftModifier | Qt::ControlModifier),
        key(Kind::KeyPress, 600, Qt::Key_Shift, {}, Qt::ShiftModifier),
        key(Kind::KeyPress, 3000, 0, {}), // a password field's
    }));
    EXPECT_TRUE(test.contains(
        QStringLiteral(R"(keyClick("a", Qt.NoModifier) // EditorPane/ScrollView/TextArea)")))
        << test.toStdString();
    EXPECT_TRUE(test.contains(
        QStringLiteral("keyClick(Qt.Key_Down, Qt.ShiftModifier | Qt.ControlModifier)")));
    EXPECT_TRUE(test.contains(
        QStringLiteral("wait(570)\n        keyPress(Qt.Key_Shift, Qt.ShiftModifier)")));
    EXPECT_TRUE(test.contains(
        QStringLiteral("wait(1000)\n        // a key in a password field (not recorded)")));
}

TEST(ReproTest, ClicksDragsDoubleClicksAndTheWheel) {
    InputEvent wheel = mouse(Kind::Wheel, 400, {5, 6});
    wheel.angleDelta = {0, -120};
    wheel.buttons = 0;
    const QString test = reproTest(input({
        mouse(Kind::MousePress, 0, {10, 20}),
        note(Kind::Focus, 5, QStringLiteral("…/TextArea")), // between press and release
        mouse(Kind::MouseRelease, 10, {10, 20}),
        mouse(Kind::MousePress, 20, {10, 20}),
        mouse(Kind::DoubleClick, 20, {10, 20}),
        mouse(Kind::MouseRelease, 30, {10, 20}),
        mouse(Kind::MousePress, 100, {1.4, 2.6}),
        mouse(Kind::MouseMove, 110, {50, 2.6}),
        mouse(Kind::MouseRelease, 120, {50, 2.6}),
        wheel,
    }));
    EXPECT_TRUE(test.contains(
        QStringLiteral("mouseDoubleClickSequence(win, 10, 20, Qt.LeftButton, Qt.NoModifier)\n"
                       "        // +5 ms focus: …/TextArea\n"
                       "        mousePress(win, 1, 3, Qt.LeftButton, Qt.NoModifier)\n"
                       "        mouseMove(win, 50, 3, -1, 1)\n"
                       "        mouseRelease(win, 50, 3, Qt.LeftButton, Qt.NoModifier)\n"
                       "        wait(280)\n"
                       "        mouseWheel(win, 5, 6, 0, -120, 0, Qt.NoModifier)")))
        << test.toStdString();
    EXPECT_FALSE(test.contains(QStringLiteral("mouseClick(")));
}

TEST(ReproTest, ALoneClickAndViewChanges) {
    const QString test = reproTest(input({
        mouse(Kind::MousePress, 0, {3, 4}),
        mouse(Kind::MouseRelease, 5, {3, 4}),
        note(Kind::View, 7, QStringLiteral(R"({"file":"b.typ"})")),
    }));
    EXPECT_TRUE(test.contains(QStringLiteral("mouseClick(win, 3, 4, Qt.LeftButton, Qt.NoModifier)\n"
                                             R"(        // +7 ms view: {"file":"b.typ"})")))
        << test.toStdString();
}
