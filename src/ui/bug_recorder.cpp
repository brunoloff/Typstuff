#include "ui/bug_recorder.hpp"

#include "project/async.hpp"
#include "project/project.hpp"
#include "report/environment.hpp"
#include "report/log_capture.hpp"
#include "ui/app_settings.hpp"

#include <QDesktopServices>
#include <QDir>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QQuickWindow>
#include <QUrl>

namespace peertype::ui {
namespace {

using report::InputEvent;

constexpr int maxLogLines = 5000;
constexpr std::size_t maxScreenshots = 30;
constexpr int screenshotMs = 5000;
constexpr qint64 clickShotMs = 2000; // at most one screenshot after a click in this time

// The window to show in screenshots: the one with the keyboard, else the first shown.
QQuickWindow *shownWindow() {
    if (auto *focused = qobject_cast<QQuickWindow *>(QGuiApplication::focusWindow()))
        return focused;
    for (QWindow *window : QGuiApplication::topLevelWindows())
        if (auto *quick = qobject_cast<QQuickWindow *>(window); quick && quick->isVisible())
            return quick;
    return nullptr;
}

// The entries of `now` that differ from `before`.
QVariantMap changes(const QVariantMap &before, const QVariantMap &now) {
    QVariantMap changed;
    for (auto it = now.cbegin(); it != now.cend(); ++it)
        if (before.value(it.key()) != it.value())
            changed.insert(it.key(), it.value());
    return changed;
}

struct Written {
    QString path;
    QString error;
};

} // namespace

BugRecorder::BugRecorder(const QString &dataFolder, project::Project &project,
                         const AppSettings &settings, QObject *parent)
    : QObject(parent), folder_(QDir(dataFolder).filePath(QStringLiteral("bug-reports"))),
      project_(project), settings_(settings) {
    ticker_.setInterval(1000);
    connect(&ticker_, &QTimer::timeout, this, &BugRecorder::tick);
    screenshotTimer_.setInterval(screenshotMs);
    connect(&screenshotTimer_, &QTimer::timeout, this,
            [this] { screenshot(QStringLiteral("timed")); });
    connect(&events_, &report::EventRecorder::recorded, this, &BugRecorder::recorded);
}

BugRecorder::~BugRecorder() {
    if (recording_)
        report::LogCapture::stop();
}

int BugRecorder::seconds() const {
    return recording_ ? static_cast<int>(events_.elapsed() / 1000) : 0;
}

QVariantMap BugRecorder::summary() const {
    std::set<QString> files = filesSeen_;
    for (const QString &path : report::changedPaths(report_.start.texts, report_.end))
        files.insert(path);
    files.erase(QString());
    const qint64 duration =
        recording_ ? events_.elapsed() : report_.started.msecsTo(report_.stopped);
    return {{QStringLiteral("durationMs"), duration},
            {QStringLiteral("events"), static_cast<int>(report_.events.size())},
            {QStringLiteral("droppedEvents"), report_.droppedEvents},
            {QStringLiteral("files"), QStringList(files.begin(), files.end())},
            {QStringLiteral("screenshots"), static_cast<int>(report_.screenshots.size())},
            {QStringLiteral("logLines"), static_cast<int>(report_.log.size())},
            {QStringLiteral("stoppedBecause"), stoppedBecause_}};
}

void BugRecorder::setView(const QVariantMap &view) {
    if (view == view_)
        return;
    if (recording_) {
        InputEvent event;
        event.kind = InputEvent::Kind::View;
        event.detail =
            QString::fromUtf8(QJsonDocument(QJsonObject::fromVariantMap(changes(view_, view)))
                                  .toJson(QJsonDocument::Compact));
        events_.add(event);
        filesSeen_.insert(view.value(QStringLiteral("file")).toString());
    }
    view_ = view;
    emit viewChanged();
}

QJsonObject BugRecorder::viewNow() {
    detail_.clear();
    emit detailWanted(); // answered at once, by setting detail
    QVariantMap all = view_;
    all.insert(detail_);
    return QJsonObject::fromVariantMap(all);
}

void BugRecorder::start() {
    if (recording_ || pending_ || saving_) {
        qWarning("A bug report is already being recorded or waits to be saved");
        return;
    }
    reset();
    report_.started = QDateTime::currentDateTime();
    report_.viewAtStart = viewNow();
    report_.environment = report::environment(project::settingsJson(settings_.values()));
    report_.start =
        report::captureProject(project_.folder(), project_.doc().texts(), project_.binaries());
    filesSeen_.insert(view_.value(QStringLiteral("file")).toString());
    askGit();
    events_.start();
    report::LogCapture::start(maxLogLines);
    recording_ = true;
    screenshot(QStringLiteral("start"));
    ticker_.start();
    screenshotTimer_.start();
    emit stateChanged();
}

void BugRecorder::stop(const QString &because) {
    if (!recording_)
        return;
    report_.viewAtEnd = viewNow();
    report_.end = project_.doc().texts();
    screenshot(QStringLiteral("stop"));
    events_.stop();
    report_.events = events_.events();
    report_.droppedEvents = events_.dropped();
    report_.log = report::LogCapture::stop();
    report_.stopped = QDateTime::currentDateTime();
    filesSeen_.insert(view_.value(QStringLiteral("file")).toString());
    stoppedBecause_ = because;
    ticker_.stop();
    screenshotTimer_.stop();
    recording_ = false;
    pending_ = true;
    emit stateChanged();
}

void BugRecorder::snapshot() {
    start();
    stop();
}

void BugRecorder::save(const QString &message) {
    if (!pending_ || saving_)
        return;
    message_ = message;
    saving_ = true;
    emit stateChanged();
    if (gitReady_)
        write();
}

void BugRecorder::discard() {
    if (!pending_ || saving_)
        return;
    reset();
    pending_ = false;
    emit stateChanged();
}

void BugRecorder::showFolder() const {
    QDir().mkpath(folder_);
    if (!QDesktopServices::openUrl(QUrl::fromLocalFile(folder_)))
        qWarning("Could not show the folder %s", qPrintable(folder_));
}

void BugRecorder::screenshot(const QString &label) {
    // The last place is kept for the screenshot at the stop.
    const std::size_t room = label == QStringLiteral("stop") ? maxScreenshots : maxScreenshots - 1;
    QQuickWindow *window = shownWindow();
    if (!recording_ || report_.screenshots.size() >= room || window == nullptr)
        return;
    const QImage image = window->grabWindow();
    if (image.isNull())
        qWarning("A bug report could not take a screenshot of %s", qPrintable(window->title()));
    else
        report_.screenshots.push_back({label, events_.elapsed(), image});
}

void BugRecorder::recorded(const InputEvent &event) {
    if (event.kind != InputEvent::Kind::MousePress ||
        (lastClickShot_ >= 0 && event.ms - lastClickShot_ < clickShotMs))
        return;
    lastClickShot_ = event.ms;
    // After the click has been handled, not while the window is delivering it.
    QTimer::singleShot(0, this, [this, generation = generation_] {
        if (generation == generation_)
            screenshot(QStringLiteral("click"));
    });
}

void BugRecorder::askGit() {
    const QString folder = project_.folder();
    gitReady_ = folder.isEmpty();
    if (gitReady_)
        return;
    project::runAsync(
        this, [folder] { return report::readGit(folder); },
        [this, generation = generation_](std::optional<report::GitState> git) {
            if (generation != generation_)
                return;
            report_.git = std::move(git);
            gitReady_ = true;
            if (saving_)
                write();
        });
}

void BugRecorder::write() {
    report_.message = message_;
    project::runAsync(
        this,
        [report = report_, folder = folder_]() -> Written {
            try {
                return {report::writeReport(folder, report), {}};
            } catch (const std::exception &error) {
                return {{}, QString::fromUtf8(error.what())};
            }
        },
        [this](const Written &written) {
            saving_ = false;
            if (written.error.isEmpty()) {
                pending_ = false;
                lastReport_ = written.path;
                reset();
            } else {
                qWarning("The bug report could not be saved: %s", qPrintable(written.error));
            }
            emit stateChanged();
            if (written.error.isEmpty())
                emit saved(written.path);
            else
                emit failed(written.error);
        });
}

void BugRecorder::reset() {
    report_ = {};
    ++generation_;
    filesSeen_.clear();
    stoppedBecause_.clear();
    message_.clear();
    lastClickShot_ = -1;
    gitReady_ = false;
}

} // namespace peertype::ui
