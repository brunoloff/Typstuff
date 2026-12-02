#pragma once

#include "report/input_events.hpp"
#include "report/project_state.hpp"
#include "report/repro_test.hpp"

#include <QDateTime>
#include <QImage>
#include <QJsonObject>
#include <QStringList>

#include <optional>
#include <vector>

namespace peertype::report {

struct Screenshot {
    QString label; // "start", "stop", "click"...
    qint64 ms{0};  // into the recording
    QImage image;
};

// Everything a bug report holds (docs/bug-reports.md).
struct BugReport {
    QString message;
    QDateTime started;
    QDateTime stopped;
    QJsonObject environment; // the build, Qt, the system, screens, windows, settings
    QJsonObject viewAtStart; // what the interface showed: file, cursor, side, panel, zoom...
    QJsonObject viewAtEnd;
    ProjectState start;
    Texts end;
    std::optional<GitState> git;
    std::vector<InputEvent> events;
    int droppedEvents{0};
    QStringList log;
    std::vector<Screenshot> screenshots;
};

// The folder name of a report started at a time: 2026-12-02-171503.
[[nodiscard]] QString reportName(const QDateTime &started);

// Writes the report into a new folder under `folder` (made if needed) and returns its path.
// The folder appears complete or not at all. Throws std::runtime_error when it cannot be
// written. Safe to call off the interface thread.
QString writeReport(const QString &folder, const BugReport &report);

// The report's files: report.json, and report.md for people.
[[nodiscard]] QJsonObject reportJson(const BugReport &report, const QString &name);
[[nodiscard]] QString reportMarkdown(const BugReport &report, const QString &name);

// Where the editor was, from a view (the start or the end).
[[nodiscard]] ReproPlace reproPlace(const QJsonObject &view);

// A path with the home folder written as "~".
[[nodiscard]] QString withoutHome(const QString &path);

} // namespace peertype::report
