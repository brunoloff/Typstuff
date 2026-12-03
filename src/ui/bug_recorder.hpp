#pragma once

#include "report/bug_report.hpp"
#include "report/event_recorder.hpp"

#include <QObject>
#include <QTimer>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

#include <set>

namespace peertype::project {
class Project;
}

namespace peertype::ui {

class AppSettings;

// Bug reports (docs/bug-reports.md): records what happens between start() and stop(), then
// keeps it with the person's message in a folder of its own under <data>/bug-reports. The
// interface tells it what it shows through `view` (bound: changes are recorded) and, when
// asked through detailWanted(), `detail` (the cursor, the scroll positions).
class BugRecorder : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("The workspace has one")
    Q_PROPERTY(bool recording READ recording NOTIFY stateChanged)
    // Stopped, waiting to be saved or discarded.
    Q_PROPERTY(bool pending READ pending NOTIFY stateChanged)
    Q_PROPERTY(bool saving READ saving NOTIFY stateChanged)
    Q_PROPERTY(int seconds READ seconds NOTIFY tick)
    // {durationMs, events, droppedEvents, files, screenshots, logLines, stoppedBecause}
    Q_PROPERTY(QVariantMap summary READ summary NOTIFY stateChanged)
    Q_PROPERTY(QString folder READ folder CONSTANT)
    Q_PROPERTY(QString lastReport READ lastReport NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap view READ view WRITE setView NOTIFY viewChanged)
    Q_PROPERTY(QVariantMap detail MEMBER detail_)

  public:
    BugRecorder(const QString &dataFolder, project::Project &project, const AppSettings &settings,
                QObject *parent = nullptr);
    ~BugRecorder() override;

    [[nodiscard]] bool recording() const { return recording_; }
    [[nodiscard]] bool pending() const { return pending_; }
    [[nodiscard]] bool saving() const { return saving_; }
    [[nodiscard]] int seconds() const;
    [[nodiscard]] QVariantMap summary() const;
    [[nodiscard]] QString folder() const { return folder_; }
    [[nodiscard]] QString lastReport() const { return lastReport_; }
    [[nodiscard]] QVariantMap view() const { return view_; }
    void setView(const QVariantMap &view);

    Q_INVOKABLE void start();
    // Stops recording; the report waits for save() or discard(). `because` is kept in it.
    Q_INVOKABLE void stop(const QString &because = {});
    // A report of how things are now, without a recording.
    Q_INVOKABLE void snapshot();
    // Writes the report with the person's message, off the interface thread: saved() or
    // failed() follows.
    Q_INVOKABLE void save(const QString &message);
    Q_INVOKABLE void discard();
    Q_INVOKABLE void showFolder() const;

  signals:
    void stateChanged();
    void tick();
    void viewChanged();
    void detailWanted();
    void saved(const QString &path);
    void failed(const QString &error);

  private:
    [[nodiscard]] QJsonObject viewNow();
    void screenshot(const QString &label);
    void recorded(const report::InputEvent &event);
    void askGit();
    void write();
    void reset();

    QString folder_;
    project::Project &project_;
    const AppSettings &settings_;
    report::EventRecorder events_;
    QTimer ticker_;
    QTimer screenshotTimer_;
    QVariantMap view_;
    QVariantMap detail_;
    bool recording_{false};
    bool pending_{false};
    bool saving_{false};
    bool gitReady_{false};
    int generation_{0}; // which recording an answer from another thread belongs to
    qint64 lastClickShot_{-1};
    QString stoppedBecause_;
    QString message_;
    QString lastReport_;
    std::set<QString> filesSeen_;
    report::BugReport report_;
};

} // namespace peertype::ui
