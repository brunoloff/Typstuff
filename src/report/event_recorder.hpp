#pragma once

#include "report/input_events.hpp"

#include <QElapsedTimer>
#include <QObject>

#include <vector>

namespace typstuff::report {

// Records the input every window of the application receives (one event filter on the
// application, so nothing has to opt in), and where the keyboard goes. Each event is kept
// once, as its window received it. At most maxEvents are kept; the rest are counted.
class EventRecorder : public QObject {
    Q_OBJECT
  public:
    explicit EventRecorder(int maxEvents = 20000, QObject *parent = nullptr);
    ~EventRecorder() override;

    // Forgets what was recorded and starts again; needs a QGuiApplication.
    void start();
    void stop();
    [[nodiscard]] bool running() const { return running_; }
    [[nodiscard]] const std::vector<InputEvent> &events() const { return events_; }
    [[nodiscard]] int dropped() const { return dropped_; }
    // Milliseconds since start().
    [[nodiscard]] qint64 elapsed() const { return clock_.isValid() ? clock_.elapsed() : 0; }
    // Adds an event of the caller's (what the interface shows), timed now.
    void add(InputEvent event);

  signals:
    void recorded(const typstuff::report::InputEvent &event);

  protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

  private:
    void focusChanged(QObject *focus);
    [[nodiscard]] bool tooSoon(const InputEvent &event);

    int maxEvents_;
    bool running_{false};
    int dropped_{0};
    qint64 lastMove_{-1};
    QElapsedTimer clock_;
    std::vector<InputEvent> events_;
    QMetaObject::Connection focusConnection_;
};

// Whether the item with the keyboard hides what is typed (a password field).
[[nodiscard]] bool passwordFocused();

} // namespace typstuff::report
