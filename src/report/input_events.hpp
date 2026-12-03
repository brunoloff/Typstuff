#pragma once

#include <QJsonObject>
#include <QPoint>
#include <QPointF>
#include <QString>

#include <optional>

class QEvent;
class QObject;
class QWindow;

namespace typstuff::report {

// One thing that happened during a recording, as a bug report keeps it: input the person
// gave a window, where the keyboard went, or what the interface showed (the open file, the
// side, the panel...).
struct InputEvent {
    enum class Kind {
        KeyPress,
        KeyRelease,
        MousePress,
        MouseRelease,
        MouseMove, // only while a button is held
        DoubleClick,
        Wheel,
        Focus, // detail: the item that has the keyboard now
        View,  // detail: what the interface shows that changed, as JSON
    };
    Kind kind{Kind::KeyPress};
    qint64 ms{0}; // since the recording started
    int key{0};   // Qt::Key
    int modifiers{0};
    QString text;
    bool autoRepeat{false};
    int button{0};
    int buttons{0};
    QPointF position;  // in the window, in logical pixels
    QPoint angleDelta; // the wheel's, in eighths of a degree
    QPoint pixelDelta; // the wheel's in pixels (touchpads, some systems' wheels), else 0
    int scrollPhase{0}; // Qt::ScrollPhase: systems differ in sending begin/update/end
    QString device;     // the wheel's device type ("Mouse", "TouchPad"…)
    QString window;    // the window's title
    QString target;    // the item under the pointer, or the one with the keyboard
    QString detail;
};

[[nodiscard]] QString kindName(InputEvent::Kind kind);
[[nodiscard]] QJsonObject toJson(const InputEvent &event);

// The event a window received, if it is input a report keeps (keys, buttons, moves with a
// button held, the wheel). With hideText (a password field has the keyboard), keys are kept
// without saying which.
[[nodiscard]] std::optional<InputEvent> describe(QWindow *window, const QEvent *event,
                                                 bool hideText);

// Where an object sits in the interface: its type (QML types without Qt's suffixes) and
// objectName, from the window's root down, the last 14 levels.
[[nodiscard]] QString itemPath(const QObject *object);

// The deepest visible item of a Qt Quick window at a point; "" for other windows.
[[nodiscard]] QString itemPathAt(QWindow *window, QPointF position);

// Qt's names for a key ("Key_A") and for modifiers ("ShiftModifier|ControlModifier").
[[nodiscard]] QString keyName(int key);
[[nodiscard]] QString modifierNames(int modifiers);

} // namespace typstuff::report
