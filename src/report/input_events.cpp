#include "report/input_events.hpp"

#include <QKeyEvent>
#include <QMetaEnum>
#include <QMouseEvent>
#include <QPointingDevice>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QStringList>
#include <QWheelEvent>

namespace typstuff::report {
namespace {

constexpr int pathLevels = 14;

QString typeName(const QObject *object) {
    // QML types' classes are named "EditorPane_QMLTYPE_12" or "QQuickItem_QML_3".
    static const QRegularExpression suffix(QStringLiteral("_QML(TYPE)?_\\d+$"));
    QString name = QString::fromLatin1(object->metaObject()->className());
    name.remove(suffix);
    if (!object->objectName().isEmpty())
        name += QLatin1Char('#') + object->objectName();
    return name;
}

const QObject *parentOf(const QObject *object) {
    if (const auto *item = qobject_cast<const QQuickItem *>(object))
        return item->parentItem();
    return object->parent();
}

std::optional<InputEvent> describeKey(const QKeyEvent *key, InputEvent event, bool hideText) {
    event.kind =
        key->type() == QEvent::KeyPress ? InputEvent::Kind::KeyPress : InputEvent::Kind::KeyRelease;
    event.modifiers = static_cast<int>(key->modifiers().toInt());
    event.autoRepeat = key->isAutoRepeat();
    if (hideText) {
        event.detail = QStringLiteral("hidden: a password field has the keyboard");
        return event;
    }
    event.key = key->key();
    event.text = key->text();
    return event;
}

std::optional<InputEvent> describeMouse(QWindow *window, const QMouseEvent *mouse,
                                        InputEvent event) {
    switch (mouse->type()) {
    case QEvent::MouseButtonPress:
        event.kind = InputEvent::Kind::MousePress;
        break;
    case QEvent::MouseButtonRelease:
        event.kind = InputEvent::Kind::MouseRelease;
        break;
    case QEvent::MouseButtonDblClick:
        event.kind = InputEvent::Kind::DoubleClick;
        break;
    default:
        if (mouse->buttons() == Qt::NoButton)
            return std::nullopt; // hovering
        event.kind = InputEvent::Kind::MouseMove;
    }
    event.button = static_cast<int>(mouse->button());
    event.buttons = static_cast<int>(mouse->buttons().toInt());
    event.modifiers = static_cast<int>(mouse->modifiers().toInt());
    event.position = mouse->position();
    event.target = itemPathAt(window, event.position);
    return event;
}

QString deviceName(QInputDevice::DeviceType type) {
    switch (type) {
    case QInputDevice::DeviceType::Mouse:
        return QStringLiteral("Mouse");
    case QInputDevice::DeviceType::TouchPad:
        return QStringLiteral("TouchPad");
    case QInputDevice::DeviceType::TouchScreen:
        return QStringLiteral("TouchScreen");
    case QInputDevice::DeviceType::Stylus:
    case QInputDevice::DeviceType::Airbrush:
    case QInputDevice::DeviceType::Puck:
        return QStringLiteral("Tablet");
    default:
        return QStringLiteral("Other");
    }
}

InputEvent describeWheel(QWindow *window, const QWheelEvent *wheel, InputEvent event) {
    event.kind = InputEvent::Kind::Wheel;
    event.modifiers = static_cast<int>(wheel->modifiers().toInt());
    event.buttons = static_cast<int>(wheel->buttons().toInt());
    event.position = wheel->position();
    event.angleDelta = wheel->angleDelta();
    event.pixelDelta = wheel->pixelDelta();
    event.scrollPhase = static_cast<int>(wheel->phase());
    if (wheel->pointingDevice() != nullptr)
        event.device = deviceName(wheel->pointingDevice()->type());
    event.target = itemPathAt(window, event.position);
    return event;
}

QString focusTarget(QWindow *window) {
    if (const auto *quick = qobject_cast<QQuickWindow *>(window))
        if (quick->activeFocusItem() != nullptr)
            return itemPath(quick->activeFocusItem());
    return {};
}

} // namespace

QString kindName(InputEvent::Kind kind) {
    switch (kind) {
    case InputEvent::Kind::KeyPress:
        return QStringLiteral("keyPress");
    case InputEvent::Kind::KeyRelease:
        return QStringLiteral("keyRelease");
    case InputEvent::Kind::MousePress:
        return QStringLiteral("mousePress");
    case InputEvent::Kind::MouseRelease:
        return QStringLiteral("mouseRelease");
    case InputEvent::Kind::MouseMove:
        return QStringLiteral("mouseMove");
    case InputEvent::Kind::DoubleClick:
        return QStringLiteral("doubleClick");
    case InputEvent::Kind::Wheel:
        return QStringLiteral("wheel");
    case InputEvent::Kind::Focus:
        return QStringLiteral("focus");
    case InputEvent::Kind::View:
        return QStringLiteral("view");
    }
    return {};
}

QJsonObject toJson(const InputEvent &e) {
    QJsonObject o{{QStringLiteral("ms"), e.ms}, {QStringLiteral("type"), kindName(e.kind)}};
    const auto put = [&o](const char *key, const QJsonValue &value, bool when) {
        if (when)
            o.insert(QLatin1StringView(key), value);
    };
    put("key", e.key, e.key != 0);
    put("keyName", keyName(e.key), e.key != 0);
    put("text", e.text, !e.text.isEmpty());
    put("autoRepeat", true, e.autoRepeat);
    put("modifiers", modifierNames(e.modifiers), e.modifiers != 0);
    put("button", e.button, e.button != 0);
    put("buttons", e.buttons, e.buttons != 0);
    const bool pointer = e.kind != InputEvent::Kind::KeyPress &&
                         e.kind != InputEvent::Kind::KeyRelease &&
                         e.kind != InputEvent::Kind::Focus && e.kind != InputEvent::Kind::View;
    put("x", e.position.x(), pointer);
    put("y", e.position.y(), pointer);
    put("angleDelta",
        QJsonObject(
            {{QStringLiteral("x"), e.angleDelta.x()}, {QStringLiteral("y"), e.angleDelta.y()}}),
        e.kind == InputEvent::Kind::Wheel);
    put("pixelDelta",
        QJsonObject(
            {{QStringLiteral("x"), e.pixelDelta.x()}, {QStringLiteral("y"), e.pixelDelta.y()}}),
        e.kind == InputEvent::Kind::Wheel);
    put("scrollPhase", e.scrollPhase, e.kind == InputEvent::Kind::Wheel);
    put("device", e.device, e.kind == InputEvent::Kind::Wheel && !e.device.isEmpty());
    put("window", e.window, !e.window.isEmpty());
    put("target", e.target, !e.target.isEmpty());
    put("detail", e.detail, !e.detail.isEmpty());
    return o;
}

std::optional<InputEvent> describe(QWindow *window, const QEvent *event, bool hideText) {
    InputEvent base;
    base.window = window->title().isEmpty() ? window->objectName() : window->title();
    switch (event->type()) {
    case QEvent::KeyPress:
    case QEvent::KeyRelease:
        base.target = focusTarget(window);
        return describeKey(static_cast<const QKeyEvent *>(event), base, hideText);
    case QEvent::MouseButtonPress:
    case QEvent::MouseButtonRelease:
    case QEvent::MouseButtonDblClick:
    case QEvent::MouseMove:
        return describeMouse(window, static_cast<const QMouseEvent *>(event), base);
    case QEvent::Wheel:
        return describeWheel(window, static_cast<const QWheelEvent *>(event), base);
    default:
        return std::nullopt;
    }
}

QString itemPath(const QObject *object) {
    QStringList levels;
    for (const QObject *o = object; o != nullptr; o = parentOf(o))
        levels.prepend(typeName(o));
    if (levels.size() > pathLevels)
        levels = QStringList{QStringLiteral("…")} + levels.mid(levels.size() - pathLevels);
    return levels.join(QLatin1Char('/'));
}

QString itemPathAt(QWindow *window, QPointF position) {
    auto *quick = qobject_cast<QQuickWindow *>(window);
    if (quick == nullptr)
        return {};
    QQuickItem *item = quick->contentItem();
    while (item != nullptr) {
        const QPointF local = item->mapFromScene(position);
        QQuickItem *child = item->childAt(local.x(), local.y());
        if (child == nullptr)
            break;
        item = child;
    }
    return item != nullptr ? itemPath(item) : QString();
}

QString keyName(int key) {
    const char *name = QMetaEnum::fromType<Qt::Key>().valueToKey(key);
    return name != nullptr ? QString::fromLatin1(name) : QStringLiteral("0x%1").arg(key, 0, 16);
}

QString modifierNames(int modifiers) {
    if (modifiers == 0)
        return QStringLiteral("NoModifier");
    return QString::fromLatin1(QMetaEnum::fromType<Qt::KeyboardModifiers>().valueToKeys(modifiers));
}

} // namespace typstuff::report
