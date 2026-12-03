// Bug reports: recording input through the application's event filter, and the log.
#include "report/event_recorder.hpp"
#include "report/log_capture.hpp"

#include <QGuiApplication>
#include <QKeyEvent>
#include <QMouseEvent>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTest>
#include <QWheelEvent>

#include <gtest/gtest.h>

#include <memory>

using typstuff::report::EventRecorder;
using typstuff::report::InputEvent;
using typstuff::report::LogCapture;
using Kind = InputEvent::Kind;

namespace {

// A window with one item, "child", over its left half.
class Recording : public ::testing::Test {
  protected:
    void SetUp() override {
        window.resize(200, 100);
        window.setTitle(QStringLiteral("Test window"));
        child = new QQuickItem(window.contentItem());
        child->setObjectName(QStringLiteral("child"));
        child->setSize(QSizeF(100, 100));
    }
    void key(QEvent::Type type, int key, const QString &text,
             Qt::KeyboardModifiers modifiers = Qt::NoModifier) {
        QKeyEvent event(type, key, modifiers, text);
        QCoreApplication::sendEvent(&window, &event);
    }
    void mouse(QEvent::Type type, QPointF at, Qt::MouseButtons buttons,
               Qt::MouseButton button = Qt::LeftButton) {
        QMouseEvent event(type, at, at, button, buttons, Qt::NoModifier);
        QCoreApplication::sendEvent(&window, &event);
    }

    QQuickWindow window;
    QQuickItem *child{nullptr};
};

} // namespace

TEST_F(Recording, KeysAndClicksAreKeptOnceWithWhereTheyWent) {
    EventRecorder recorder;
    recorder.start();
    key(QEvent::KeyPress, Qt::Key_A, QStringLiteral("A"), Qt::ShiftModifier);
    key(QEvent::KeyRelease, Qt::Key_A, QStringLiteral("A"), Qt::ShiftModifier);
    mouse(QEvent::MouseButtonPress, {20, 30}, Qt::LeftButton);
    mouse(QEvent::MouseButtonRelease, {20, 30}, Qt::NoButton);
    QWheelEvent wheel({150, 50}, {150, 50}, {0, -15}, {0, -120}, Qt::NoButton, Qt::NoModifier,
                      Qt::ScrollUpdate, false);
    QCoreApplication::sendEvent(&window, &wheel);
    recorder.stop();
    key(QEvent::KeyPress, Qt::Key_B, QStringLiteral("b")); // after the stop: not kept

    const auto &events = recorder.events();
    ASSERT_EQ(events.size(), 5U);
    EXPECT_EQ(events[0].kind, Kind::KeyPress);
    EXPECT_EQ(events[0].key, Qt::Key_A);
    EXPECT_EQ(events[0].text, QStringLiteral("A"));
    EXPECT_EQ(events[0].modifiers, static_cast<int>(Qt::ShiftModifier));
    EXPECT_EQ(events[0].window, QStringLiteral("Test window"));
    EXPECT_EQ(events[2].kind, Kind::MousePress);
    EXPECT_EQ(events[2].position, QPointF(20, 30));
    EXPECT_TRUE(events[2].target.endsWith(QStringLiteral("QQuickItem#child")))
        << events[2].target.toStdString();
    EXPECT_EQ(events[3].kind, Kind::MouseRelease);
    EXPECT_EQ(events[4].kind, Kind::Wheel);
    EXPECT_EQ(events[4].angleDelta, QPoint(0, -120));
    EXPECT_EQ(events[4].pixelDelta, QPoint(0, -15)); // how the system's wheel differs
    EXPECT_EQ(events[4].scrollPhase, static_cast<int>(Qt::ScrollUpdate));
    EXPECT_FALSE(events[4].device.isEmpty());
    const QJsonObject json = toJson(events[4]);
    EXPECT_EQ(json[QStringLiteral("pixelDelta")][QStringLiteral("y")].toInt(), -15);
    EXPECT_FALSE(toJson(events[0]).contains(QStringLiteral("pixelDelta"))); // keys have none
    EXPECT_FALSE(events[4].target.contains(QStringLiteral("child"))); // the right half
    EXPECT_LE(events[0].ms, events[4].ms);
}

TEST_F(Recording, MovesAreKeptOnlyWithAButtonHeldAndThinned) {
    EventRecorder recorder;
    recorder.start();
    mouse(QEvent::MouseMove, {5, 5}, Qt::NoButton, Qt::NoButton); // hovering
    mouse(QEvent::MouseMove, {6, 5}, Qt::LeftButton, Qt::NoButton);
    mouse(QEvent::MouseMove, {7, 5}, Qt::LeftButton, Qt::NoButton); // within 16 ms
    QTest::qWait(30);
    mouse(QEvent::MouseMove, {8, 5}, Qt::LeftButton, Qt::NoButton);
    mouse(QEvent::MouseButtonDblClick, {8, 5}, Qt::LeftButton);
    ASSERT_EQ(recorder.events().size(), 3U);
    EXPECT_EQ(recorder.events()[0].kind, Kind::MouseMove);
    EXPECT_EQ(recorder.events()[0].buttons, static_cast<int>(Qt::LeftButton));
    EXPECT_EQ(recorder.events()[1].position, QPointF(8, 5));
    EXPECT_EQ(recorder.events()[2].kind, Kind::DoubleClick);
}

TEST_F(Recording, EventsToItemsAreNotKeptTwice) {
    EventRecorder recorder;
    recorder.start();
    QKeyEvent event(QEvent::KeyPress, Qt::Key_C, Qt::NoModifier, QStringLiteral("c"));
    QCoreApplication::sendEvent(child, &event); // as the window passes it on
    EXPECT_TRUE(recorder.events().empty());
}

TEST_F(Recording, KeepsAtMostItsLimitAndCountsTheRest) {
    EventRecorder recorder(2);
    recorder.start();
    for (int i = 0; i < 5; ++i)
        key(QEvent::KeyPress, Qt::Key_X, QStringLiteral("x"));
    EXPECT_EQ(recorder.events().size(), 2U);
    EXPECT_EQ(recorder.dropped(), 3);
    recorder.start(); // starting again forgets
    EXPECT_TRUE(recorder.events().empty());
    EXPECT_EQ(recorder.dropped(), 0);
    EXPECT_THROW(EventRecorder(0), std::invalid_argument);
}

TEST_F(Recording, AddedEventsAreTimedAndOnlyWhileRunning) {
    EventRecorder recorder;
    InputEvent view;
    view.kind = Kind::View;
    view.detail = QStringLiteral(R"({"file":"a.typ"})");
    recorder.add(view);
    EXPECT_TRUE(recorder.events().empty());
    recorder.start();
    recorder.add(view);
    ASSERT_EQ(recorder.events().size(), 1U);
    EXPECT_EQ(recorder.events()[0].detail, view.detail);
}

TEST(PasswordField, KeysAreRecordedWithoutSayingWhich) {
    QQmlEngine engine;
    QQmlComponent component(&engine);
    component.setData(R"(import QtQuick
        Window {
            width: 200; height: 100; visible: true
            TextInput { objectName: "secret"; echoMode: TextInput.Password; focus: true; width: 100; height: 20 }
        })",
                      QUrl());
    std::unique_ptr<QObject> object(component.create());
    ASSERT_NE(object, nullptr) << component.errorString().toStdString();
    auto *window = qobject_cast<QQuickWindow *>(object.get());
    window->requestActivate();
    ASSERT_TRUE(QTest::qWaitForWindowActive(window));
    ASSERT_TRUE(typstuff::report::passwordFocused());

    EventRecorder recorder;
    recorder.start();
    QTest::keyClick(window, Qt::Key_S);
    recorder.stop();
    ASSERT_EQ(recorder.events().size(), 2U);
    EXPECT_EQ(recorder.events()[0].key, 0);
    EXPECT_TRUE(recorder.events()[0].text.isEmpty());
    EXPECT_FALSE(recorder.events()[0].detail.isEmpty());
    EXPECT_TRUE(recorder.events()[0].target.endsWith(QStringLiteral("#secret")));
}

namespace {

QStringList passedOn;

void earlierHandler(QtMsgType, const QMessageLogContext &, const QString &message) {
    passedOn.append(message);
}

} // namespace

TEST(LogCapture, CopiesMessagesAndPassesThemOn) {
    const QtMessageHandler before = qInstallMessageHandler(earlierHandler);
    passedOn.clear();
    LogCapture::start(10);
    EXPECT_TRUE(LogCapture::running());
    qWarning("Something odd: %d", 42);
    const QStringList lines = LogCapture::stop();
    EXPECT_FALSE(LogCapture::running());
    qWarning("After the stop");
    qInstallMessageHandler(before);
    ASSERT_EQ(lines.size(), 1);
    EXPECT_TRUE(lines[0].contains(QStringLiteral("warning")));
    EXPECT_TRUE(lines[0].endsWith(QStringLiteral("Something odd: 42")));
    EXPECT_EQ(passedOn,
              QStringList({QStringLiteral("Something odd: 42"), QStringLiteral("After the stop")}));
}

TEST(LogCapture, KeepsAtMostItsLimitAndRunsOnce) {
    LogCapture::start(2);
    EXPECT_THROW(LogCapture::start(2), std::logic_error);
    for (int i = 0; i < 5; ++i)
        qInfo("line %d", i);
    const QStringList lines = LogCapture::stop();
    ASSERT_EQ(lines.size(), 3);
    EXPECT_EQ(lines[2], QStringLiteral("(3 more lines were left out)"));
    EXPECT_TRUE(LogCapture::stop().isEmpty()); // not running
}

int main(int argc, char **argv) {
    QGuiApplication application(argc, argv);
    ::testing::InitGoogleTest(&argc, argv);
    return RUN_ALL_TESTS();
}
