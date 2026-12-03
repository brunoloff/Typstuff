#include "report/bug_report.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>

#include <stdexcept>

namespace typstuff::report {
namespace {

void writeFile(const QDir &dir, const QString &path, const QByteArray &bytes) {
    const QString clean = QDir::cleanPath(path);
    if (clean.startsWith(QStringLiteral("..")) || QDir::isAbsolutePath(clean))
        throw std::runtime_error("A bug report cannot hold " + path.toStdString());
    const QString target = dir.filePath(clean);
    QDir().mkpath(QFileInfo(target).path());
    QFile file(target);
    if (!file.open(QIODevice::WriteOnly) || file.write(bytes) != bytes.size())
        throw std::runtime_error("Could not write " + target.toStdString() + ": " +
                                 file.errorString().toStdString());
}

void writeTexts(const QDir &dir, const QString &under, const Texts &texts) {
    for (const auto &[path, text] : texts)
        writeFile(dir, under + QLatin1Char('/') + path, text.toUtf8());
}

void writeEvents(const QDir &dir, const std::vector<InputEvent> &events) {
    QByteArray lines;
    for (const InputEvent &event : events)
        lines += QJsonDocument(toJson(event)).toJson(QJsonDocument::Compact) + '\n';
    writeFile(dir, QStringLiteral("events.jsonl"), lines);
}

void writeScreenshots(const QDir &dir, const std::vector<Screenshot> &screenshots) {
    dir.mkpath(QStringLiteral("screenshots"));
    int number = 0;
    for (const Screenshot &shot : screenshots) {
        const QString path = dir.filePath(QStringLiteral("screenshots/%1-%2.png")
                                              .arg(++number, 2, 10, QLatin1Char('0'))
                                              .arg(shot.label));
        if (!shot.image.save(path))
            throw std::runtime_error("Could not save the screenshot " + path.toStdString());
    }
}

Texts changedTexts(const BugReport &report) {
    Texts changed;
    for (const QString &path : changedPaths(report.start.texts, report.end))
        if (report.end.contains(path))
            changed.emplace(path, report.end.at(path));
    return changed;
}

void writeContents(const QDir &dir, const BugReport &report, const QString &name) {
    writeFile(dir, QStringLiteral("report.json"), QJsonDocument(reportJson(report, name)).toJson());
    writeFile(dir, QStringLiteral("report.md"), reportMarkdown(report, name).toUtf8());
    writeTexts(dir, QStringLiteral("start"), report.start.texts);
    for (const auto &[path, bytes] : report.start.binaries)
        writeFile(dir, QStringLiteral("start/") + path, bytes);
    writeTexts(dir, QStringLiteral("end"), changedTexts(report));
    writeFile(dir, QStringLiteral("end.diff"), textDiff(report.start.texts, report.end).toUtf8());
    if (report.git && !report.git->patch.isEmpty())
        writeFile(dir, QStringLiteral("git.patch"), report.git->patch);
    writeEvents(dir, report.events);
    writeFile(dir, QStringLiteral("log.txt"), report.log.join(QLatin1Char('\n')).toUtf8());
    writeScreenshots(dir, report.screenshots);
    const ReproInput repro{name,
                           report.message,
                           report.start,
                           reproPlace(report.viewAtStart),
                           reproPlace(report.viewAtEnd),
                           report.events};
    writeFile(dir, QStringLiteral("tst_repro.qml"), reproTest(repro).toUtf8());
}

QString freeName(const QDir &root, const QString &base) {
    QString name = base;
    for (int n = 2; root.exists(name) || root.exists(name + QStringLiteral(".partial")); ++n)
        name = base + QStringLiteral("-%1").arg(n);
    return name;
}

} // namespace

QString reportName(const QDateTime &started) {
    return started.toString(QStringLiteral("yyyy-MM-dd-HHmmss"));
}

QString writeReport(const QString &folder, const BugReport &report) {
    QDir root(folder);
    if (!root.mkpath(QStringLiteral(".")))
        throw std::runtime_error("Could not make the folder " + folder.toStdString());
    const QString name = freeName(root, reportName(report.started));
    const QString partial = name + QStringLiteral(".partial");
    QDir dir(root.filePath(partial));
    try {
        root.mkpath(partial);
        writeContents(dir, report, name);
    } catch (...) {
        dir.removeRecursively();
        throw;
    }
    if (!root.rename(partial, name))
        throw std::runtime_error("Could not name the report " + name.toStdString());
    return root.filePath(name);
}

} // namespace typstuff::report
