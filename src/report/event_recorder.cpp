#include "report/event_recorder.hpp"

#include <QGuiApplication>
#include <QVariant>
#include <QWindow>

#include <stdexcept>
namespace typstuff::report {
namespace {

// Moves with a button held come many times a frame; one per 16 ms is enough to replay a drag.
constexpr qint64 moveInterval = 16;

} // namespace

bool passwordFocused() {
    const QObject *focus = QGuiApplication::focusObject();
    if (focus == nullptr)
        return false;
    // TextInput.echoMode (and TextField's): anything but Normal (0) hides the text.
    const QVariant echo = focus->property("echoMode");
    return echo.isValid() && echo.toInt() != 0;
}

EventRecorder::EventRecorder(int maxEvents, QObject *parent)
    : QObject(parent), maxEvents_(maxEvents) {
    if (maxEvents <= 0)
        throw std::invalid_argument("EventRecorder needs room for at least one event");
}

EventRecorder::~EventRecorder() { stop(); }

void EventRecorder::start() {
    stop();
    events_.clear();
    dropped_ = 0;
    lastMove_ = -1;
    clock_.start();
    running_ = true;
    qGuiApp->installEventFilter(this);
    focusConnection_ =
        connect(qGuiApp, &QGuiApplication::focusObjectChanged, this, &EventRecorder::focusChanged);
}

void EventRecorder::stop() {
    if (!running_)
        return;
    running_ = false;
    if (qGuiApp != nullptr)
        qGuiApp->removeEventFilter(this);
    disconnect(focusConnection_);
}

void EventRecorder::add(InputEvent event) {
    if (!running_)
        return;
    event.ms = elapsed();
    if (static_cast<int>(events_.size()) >= maxEvents_) {
        ++dropped_;
        return;
    }
    events_.push_back(event);
    emit recorded(events_.back());
}

bool EventRecorder::tooSoon(const InputEvent &event) {
    if (event.kind != InputEvent::Kind::MouseMove)
        return false;
    const qint64 now = elapsed();
    if (lastMove_ >= 0 && now - lastMove_ < moveInterval)
        return true;
    lastMove_ = now;
    return false;
}

bool EventRecorder::eventFilter(QObject *watched, QEvent *event) {
    // Windows receive input first and pass it on to their items: taking it at the window keeps
    // each event once.
    if (running_ && watched->isWindowType()) {
        auto *window = static_cast<QWindow *>(watched);
        if (auto described = describe(window, event, passwordFocused()))
            if (!tooSoon(*described))
                add(*described);
    }
    return QObject::eventFilter(watched, event);
}

void EventRecorder::focusChanged(QObject *focus) {
    InputEvent event;
    event.kind = InputEvent::Kind::Focus;
    event.detail = focus != nullptr ? itemPath(focus) : QStringLiteral("(none)");
    add(event);
}

} // namespace typstuff::report
