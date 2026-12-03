#include "ui/dev_reload.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QSaveFile>

namespace typstuff::ui {

namespace {

// How long the program file must stay the same before it counts as built (a link writes it
// in several goes).
constexpr int settleMs = 1500;

// The view the reload kept in `path`, the file then taken away (it is for one start only).
QVariantMap takeView(const QString &path) {
    if (path.isEmpty())
        return {};
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        qWarning("typstuff could not read the view kept for the reload (%s): %s", qPrintable(path),
                 qPrintable(file.errorString()));
        return {};
    }
    QJsonParseError error{};
    const QJsonDocument json = QJsonDocument::fromJson(file.readAll(), &error);
    file.close();
    file.remove();
    if (error.error != QJsonParseError::NoError)
        qWarning("typstuff could not read the view kept for the reload: %s",
                 qPrintable(error.errorString()));
    return json.object().toVariantMap();
}

} // namespace

DevReload::DevReload(QString program, QString dataFolder, bool watching, QObject *parent)
    : QObject(parent), program_(std::move(program)), dataFolder_(std::move(dataFolder)),
      watching_(watching), started_(QFileInfo(program_).lastModified()),
      restored_(takeView(qEnvironmentVariable("TYPSTUFF_RELOAD_VIEW"))) {
    qunsetenv("TYPSTUFF_RELOAD_VIEW"); // not for the programs this one starts
    settle_.setSingleShot(true);
    settle_.setInterval(settleMs);
    connect(&settle_, &QTimer::timeout, this, &DevReload::settled);
    if (!watching_)
        return;
    watcher_.addPath(program_);
    watcher_.addPath(QFileInfo(program_).absolutePath());
    connect(&watcher_, &QFileSystemWatcher::fileChanged, this, &DevReload::changed);
    connect(&watcher_, &QFileSystemWatcher::directoryChanged, this, &DevReload::changed);
}

// The program file was written, or replaced (then it is watched again): wait for it to settle.
void DevReload::changed() {
    if (!watcher_.files().contains(program_) && QFileInfo::exists(program_))
        watcher_.addPath(program_);
    size_ = QFileInfo(program_).size();
    settle_.start();
}

void DevReload::settled() {
    const QFileInfo program(program_);
    if (!program.exists() || !program.isExecutable() || program.lastModified() <= started_)
        return;
    if (program.size() != size_) { // still being written
        size_ = program.size();
        settle_.start();
        return;
    }
    if (!ready_) {
        ready_ = true;
        emit readyChanged();
    }
}

QString DevReload::viewFile() const {
    return QDir(dataFolder_).filePath(QStringLiteral("reload-view.json"));
}

void DevReload::reload(const QString &folder) {
    emit viewWanted();
    QSaveFile file(viewFile());
    if (!file.open(QIODevice::WriteOnly) ||
        file.write(QJsonDocument(QJsonObject::fromVariantMap(view_)).toJson()) < 0 ||
        !file.commit()) {
        qWarning("typstuff could not keep the view for the reload (%s): %s", qPrintable(viewFile()),
                 qPrintable(file.errorString()));
        return;
    }
    folder_ = folder;
    QCoreApplication::quit();
}

std::optional<DevReload::Command> DevReload::relaunchCommand() const {
    if (!folder_)
        return std::nullopt;
    QProcessEnvironment environment = QProcessEnvironment::systemEnvironment();
    environment.insert(QStringLiteral("TYPSTUFF_RELOAD_VIEW"), viewFile());
    return Command{program_, folder_->isEmpty() ? QStringList() : QStringList{*folder_},
                   environment};
}

bool DevReload::relaunch() const {
    const std::optional<Command> command = relaunchCommand();
    if (!command)
        return false;
    QProcess process;
    process.setProgram(command->program);
    process.setArguments(command->arguments);
    process.setProcessEnvironment(command->environment);
    if (!process.startDetached()) {
        qWarning("typstuff could not start the new build %s: %s", qPrintable(command->program),
                 qPrintable(process.errorString()));
        return false;
    }
    return true;
}

} // namespace typstuff::ui
