#pragma once

#include <QObject>
#include <QString>
#include <QTemporaryDir>
#include <QVariantMap>

#include <memory>
#include <vector>

namespace typstuff::testing {

// What the app tests (tests/app) need beyond the app itself: projects in temporary folders,
// their files on disk, and the clipboard. AppTest in QML.
class AppFixture : public QObject {
    Q_OBJECT
  public:
    // A new project folder with these files ({path: text}); with git, a repository whose first
    // commit holds them (and a bare "remote" it can push to). Returns the folder, or "".
    Q_INVOKABLE QString makeProject(const QVariantMap &files, bool git = false);
    // A copy of a folder (a real document to try, never the original), or "" when it fails.
    Q_INVOKABLE QString copyFolder(const QString &source);
    // An environment variable ("" when unset).
    Q_INVOKABLE QString env(const QString &name) const;
    // A file of a project as it is on disk ("" when missing).
    Q_INVOKABLE QString readFile(const QString &folder, const QString &path) const;
    // Writes a file of a project, as another program would.
    Q_INVOKABLE bool writeFile(const QString &folder, const QString &path, const QString &text);
    Q_INVOKABLE bool exists(const QString &folder, const QString &path) const;
    // The names in a folder, sorted (empty when it is missing).
    Q_INVOKABLE QStringList entries(const QString &folder) const;
    // A file's bytes from the tests' own folder (tests/app/data), for binary files (images).
    Q_INVOKABLE bool copyData(const QString &name, const QString &folder, const QString &path);
    // The app's data folder (settings, keys) for these tests.
    Q_INVOKABLE QString dataFolder() const;
    // The LaTeX corpus's folder (tests/latex), and whether this build has LaTeX's engine.
    Q_INVOKABLE QString latexCorpus() const { return QStringLiteral(TYPSTUFF_LATEX_CORPUS); }
    Q_INVOKABLE bool hasLatexEngine() const;
    Q_INVOKABLE QString clipboardText() const;
    Q_INVOKABLE void setClipboardText(const QString &text);
    // git's output in a folder (for checking commits), or "" when it fails.
    Q_INVOKABLE QString git(const QString &folder, const QStringList &arguments) const;
    // A picture of a window as shown, popups included, saved to a file (for looking at a
    // layout). Returns whether it was saved.
    Q_INVOKABLE bool grabWindow(QObject *window, const QString &file) const;
    // The keys of every Shortcut under root (its sequence or sequences, standard keys as this
    // platform binds them), each as keySequence writes it.
    Q_INVOKABLE QStringList shortcutKeys(QObject *root) const;
    // A key sequence as Qt reads text ("Ctrl+PgDown"), written the one way ("" when not one).
    Q_INVOKABLE QString keySequence(const QString &text) const;

  private:
    std::vector<std::unique_ptr<QTemporaryDir>> folders_;
};

} // namespace typstuff::testing
