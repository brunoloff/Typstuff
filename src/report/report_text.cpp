#include "report/bug_report.hpp"

#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>

namespace peertype::report {
namespace {

QJsonArray paths(const auto &files) {
    QJsonArray list;
    for (const auto &[path, value] : files)
        list.append(path);
    return list;
}

QJsonObject projectJson(const BugReport &report) {
    QJsonObject skipped;
    for (const auto &[path, size] : report.start.skipped)
        skipped.insert(path, size);
    return {{QStringLiteral("folder"), withoutHome(report.start.folder)},
            {QStringLiteral("texts"), paths(report.start.texts)},
            {QStringLiteral("binaries"), paths(report.start.binaries)},
            {QStringLiteral("skippedBinaries"), skipped},
            {QStringLiteral("changed"),
             QJsonArray::fromStringList(changedPaths(report.start.texts, report.end))}};
}

QJsonValue gitJson(const std::optional<GitState> &git) {
    if (!git)
        return QJsonValue::Null;
    return QJsonObject{
        {QStringLiteral("root"), withoutHome(git->root)},
        {QStringLiteral("prefix"), git->prefix},
        {QStringLiteral("commit"), git->commit},
        {QStringLiteral("branch"), git->branch},
        {QStringLiteral("status"), git->status},
        {QStringLiteral("patch"), git->patch.isEmpty() ? QString() : QStringLiteral("git.patch")}};
}

QJsonArray screenshotsJson(const std::vector<Screenshot> &screenshots) {
    QJsonArray list;
    int number = 0;
    for (const Screenshot &shot : screenshots)
        list.append(QJsonObject{{QStringLiteral("file"), QStringLiteral("screenshots/%1-%2.png")
                                                             .arg(++number, 2, 10, QLatin1Char('0'))
                                                             .arg(shot.label)},
                                {QStringLiteral("ms"), shot.ms}});
    return list;
}

QString duration(const BugReport &report) {
    const double seconds = static_cast<double>(report.started.msecsTo(report.stopped)) / 1000.0;
    return QString::number(seconds, 'f', 1) + QStringLiteral(" s");
}

QString json(const QJsonValue &value) {
    const QJsonDocument document =
        value.isObject() ? QJsonDocument(value.toObject()) : QJsonDocument(value.toArray());
    return QString::fromUtf8(document.toJson(QJsonDocument::Indented)).trimmed();
}

QString reproduceSection(const BugReport &report) {
    QString text = QStringLiteral("## Reproducing it\n\n");
    if (report.git && !report.git->commit.isEmpty())
        text += QStringLiteral("1. The project is a git repository at commit `%1`%2; `git.patch` "
                               "holds its uncommitted changes then (`git apply --binary`).\n")
                    .arg(report.git->commit,
                         report.git->prefix.isEmpty()
                             ? QString()
                             : QStringLiteral(" (folder `%1`)").arg(report.git->prefix));
    text +=
        QStringLiteral(
            "%1. `start/` holds every text of the project as the editors had it when the recording "
            "started (saved or not), and its small other files. Open a copy of it in PeerType.\n"
            "%2. Put the editor where `view.start` in report.json says (file, cursor), then replay "
            "`events.jsonl` (window pixels; the screenshots show the layout).\n"
            "%3. `end/` and `end.diff` show the texts at the end. `tst_repro.qml` is a Qt Quick "
            "Test skeleton doing all of this; adapt it in tests/app.\n")
            .arg(report.git ? 2 : 1)
            .arg(report.git ? 3 : 2)
            .arg(report.git ? 4 : 3);
    return text;
}

} // namespace

QString withoutHome(const QString &path) {
    const QString home = QDir::homePath();
    if (path == home || path.startsWith(home + QLatin1Char('/')))
        return QLatin1Char('~') + path.mid(home.size());
    return path;
}

ReproPlace reproPlace(const QJsonObject &view) {
    return {view.value(QStringLiteral("file")).toString(),
            view.value(QStringLiteral("cursor")).toInt(-1),
            view.value(QStringLiteral("anchor")).toInt(-1),
            view.value(QStringLiteral("side")).toString(),
            QSize(view.value(QStringLiteral("windowWidth")).toInt(),
                  view.value(QStringLiteral("windowHeight")).toInt())};
}

QJsonObject reportJson(const BugReport &report, const QString &name) {
    return {{QStringLiteral("name"), name},
            {QStringLiteral("message"), report.message},
            {QStringLiteral("started"), report.started.toString(Qt::ISODateWithMs)},
            {QStringLiteral("stopped"), report.stopped.toString(Qt::ISODateWithMs)},
            {QStringLiteral("durationMs"), report.started.msecsTo(report.stopped)},
            {QStringLiteral("environment"), report.environment},
            {QStringLiteral("view"), QJsonObject{{QStringLiteral("start"), report.viewAtStart},
                                                 {QStringLiteral("end"), report.viewAtEnd}}},
            {QStringLiteral("project"), projectJson(report)},
            {QStringLiteral("git"), gitJson(report.git)},
            {QStringLiteral("events"),
             QJsonObject{{QStringLiteral("file"), QStringLiteral("events.jsonl")},
                         {QStringLiteral("count"), static_cast<qint64>(report.events.size())},
                         {QStringLiteral("dropped"), report.droppedEvents}}},
            {QStringLiteral("logLines"), report.log.size()},
            {QStringLiteral("screenshots"), screenshotsJson(report.screenshots)}};
}

QString reportMarkdown(const BugReport &report, const QString &name) {
    // The person's words are put in as they are, never through arg(), which would read any
    // "%1" in them.
    const QStringList changed = changedPaths(report.start.texts, report.end);
    QString text = QStringLiteral("# Bug report ") + name +
                   QStringLiteral("\n\n## What went wrong\n\n") +
                   (report.message.isEmpty() ? QStringLiteral("(no message)") : report.message) +
                   QStringLiteral("\n\n## The recording\n\n");
    text +=
        QStringLiteral("- From %1 to %2 (%3), %4 events%5, %6 log lines, %7 screenshots.\n")
            .arg(report.started.toString(Qt::ISODate), report.stopped.toString(Qt::ISODate),
                 duration(report), QString::number(report.events.size()),
                 report.droppedEvents > 0
                     ? QStringLiteral(" (%1 more dropped)").arg(report.droppedEvents)
                     : QString(),
                 QString::number(report.log.size()), QString::number(report.screenshots.size()));
    text += QStringLiteral("- Changed during it: ") +
            (changed.isEmpty() ? QStringLiteral("nothing") : changed.join(QStringLiteral(", "))) +
            QStringLiteral(".\n\n");
    text += reproduceSection(report);
    text += QStringLiteral(
                "\n## Where it happened\n\n```json\n%1\n```\n\n## The interface at the start\n\n"
                "```json\n%2\n```\n")
                .arg(json(report.environment), json(report.viewAtStart));
    return text;
}

} // namespace peertype::report
