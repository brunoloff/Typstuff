#pragma once

#include <QDateTime>
#include <QFileSystemWatcher>
#include <QObject>
#include <QProcessEnvironment>
#include <QTimer>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

namespace typstuff::ui {

// A development build offers to reload itself when it is built again (docs/bug-reports.md,
// "Reloading a new build"): it watches its own program file; once a newer one has settled, ready
// turns true. reload() asks the window for what it shows (viewWanted: it sets view), keeps that
// in a file, and quits as usual (saving, pushing); relaunch() then starts the new program on the
// same project with TYPSTUFF_RELOAD_VIEW naming the file, and the new one reads it as restored.
class DevReload : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("The workspace has one")
    Q_PROPERTY(bool available READ available CONSTANT)
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    Q_PROPERTY(QVariantMap view MEMBER view_)
    Q_PROPERTY(QVariantMap restored READ restored CONSTANT)

  public:
    // program: the file to watch and start again; dataFolder: where the view is kept between
    // the two; watching: whether to (development builds). restored is read (and the file taken
    // away) from the environment's TYPSTUFF_RELOAD_VIEW.
    DevReload(QString program, QString dataFolder, bool watching, QObject *parent = nullptr);

    [[nodiscard]] bool available() const { return watching_; }
    [[nodiscard]] bool ready() const { return ready_; }
    [[nodiscard]] QVariantMap restored() const { return restored_; }

    // Keeps the window's view for the new program on `folder` (the project open, or "") and
    // quits.
    Q_INVOKABLE void reload(const QString &folder);

    // What starts the new program once this one has quit: {program, arguments, environment}.
    struct Command {
        QString program;
        QStringList arguments;
        QProcessEnvironment environment;
    };
    // The command, after reload() asked for it.
    [[nodiscard]] std::optional<Command> relaunchCommand() const;
    // Starts it (from main, once the event loop is over); whether there was one to start.
    bool relaunch() const;

  signals:
    void readyChanged();
    void viewWanted();

  private:
    void changed();
    void settled();
    [[nodiscard]] QString viewFile() const;

    QString program_;
    QString dataFolder_;
    bool watching_;
    QDateTime started_;
    qint64 size_{-1};
    bool ready_{false};
    QFileSystemWatcher watcher_;
    QTimer settle_;
    QVariantMap view_;
    QVariantMap restored_;
    std::optional<QString> folder_; // set by reload()
};

} // namespace typstuff::ui
