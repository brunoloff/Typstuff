#pragma once

#include "doc/project_doc.hpp"
#include "document/compiler.hpp"
#include "git/git.hpp"
#include "project/authorship.hpp"
#include "project/backends.hpp"
#include "project/folder_files.hpp"
#include "project/submodules.hpp"

#include <QFileSystemWatcher>
#include <QObject>
#include <QSet>
#include <QTimer>

#include <memory>
#include <optional>
#include <stdexcept>

namespace typstuff::project {

class ProjectError : public std::runtime_error {
  public:
    using std::runtime_error::runtime_error;
};

// Where an open project's text started: the commit (when the folder is in a repository with
// one) and that commit's text files.
struct Origin {
    QByteArray commit; // empty outside a repository or before the first commit
    doc::Texts texts;  // with its submodules' texts, as of their gitlinks
    std::vector<Submodule> submodules;
    QByteArray submoduleKey; // see project::submoduleKey
    QSet<QString> committed; // the commit's files in the folder, texts or not
};

// An open project: a folder, the session document holding its texts, and the compiler that
// follows them (docs/design.md). The document starts from the folder's last commit; what the
// working tree changed since then becomes local edits. Saving writes the texts to the folder.
class Project : public QObject {
    Q_OBJECT

  public:
    Project(const typst::WorldOptions &options, QObject *parent = nullptr);
    ~Project() override;

    // Opens a folder as this device's `me`; throws ProjectError if it cannot be read.
    // mainFile: the file to compile, if it is there (the one chosen last time); otherwise
    // main.typ, or else the first Typst file, or else main.tex or the first LaTeX file with a
    // \documentclass.
    void open(const QString &folder, const doc::ClientInfo &me, const QString &mainFile = {});
    // No folder open any more (back to nothing to edit); what was unsaved is the caller's to
    // save first.
    void close();

    [[nodiscard]] const QString &folder() const { return folder_; }
    [[nodiscard]] const std::optional<git::Repository> &repository() const { return repository_; }
    // The folder's path inside its repository ("" at its root).
    [[nodiscard]] const QString &prefix() const { return prefix_; }
    [[nodiscard]] const Origin &origin() const { return origin_; }
    // The submodules in the folder (as of the commit opened), and those not checked out.
    [[nodiscard]] const std::vector<Submodule> &submodules() const { return origin_.submodules; }
    [[nodiscard]] QStringList missingSubmodules() const;
    // What peers must share to edit together: the commit the text is based on, and the
    // submodules' state when the project was opened (their texts are in the starting text).
    [[nodiscard]] QByteArray sessionKey() const;
    [[nodiscard]] doc::ProjectDoc &doc() { return *doc_; }
    [[nodiscard]] const doc::ProjectDoc &doc() const { return *doc_; }
    [[nodiscard]] const Binaries &binaries() const { return binaries_; }
    [[nodiscard]] document::Compiler &compiler() { return compiler_; }
    // The language of the document's files: its main file's (Typst's until it has one).
    [[nodiscard]] const language::Language &documentLanguage() const;
    // What the document's engine answers.
    [[nodiscard]] Capabilities capabilities() const { return capabilitiesOf(backend_); }
    // Whether a file is in the document's language (a Typst file of a Typst document).
    [[nodiscard]] bool inDocumentLanguage(const QString &path) const;
    // What LaTeX's worlds are made with (formats kept in the app's data folder; Settings'
    // engine and Shelf downloads); the next world made takes them.
    void setLatexOptions(const LatexOptions &options) { latexOptions_ = options; }
    [[nodiscard]] const LatexOptions &latexOptions() const { return latexOptions_; }
    // Makes a world of the engine that compiles the main file (for another compiler).
    [[nodiscard]] document::WorldFactory worldFactory() const;
    [[nodiscard]] const doc::ClientInfo &me() const { return me_; }
    // The document right after its starting state, before anyone's changes: what the first
    // squash attributes changes from.
    [[nodiscard]] const doc::Snapshot &startSnapshot() const { return startSnapshot_; }

    [[nodiscard]] QStringList paths() const;
    [[nodiscard]] const QString &mainFile() const { return mainFile_; }
    // Ignored for a file that cannot be one.
    void setMainFile(const QString &path);
    // Whether a project text can be the document's entry point (see isMainCandidate).
    [[nodiscard]] bool canBeMainFile(const QString &path) const;

    // Local changes, from this device's editor. They return false, changing nothing, when the
    // document refuses them (a missing file, a bad position or path).
    bool edit(const QString &path, qsizetype position, qsizetype removed, const QString &inserted);
    bool addFile(const QString &path, const QString &text);
    // This device's change to a file's text made elsewhere than its editor (restoring a past
    // commit): editors showing the file are told. False for a missing file.
    bool replaceText(const QString &path, const QString &text);
    // A file that is not text (an image) for the compiler, written to the folder unless it is
    // there already: false for a path outside the project or a text file's.
    bool addBinary(const QString &path, const QByteArray &bytes);
    bool removeFile(const QString &path);
    // Reads the folder again for files other programs added, changed or removed (see
    // project_disk.cpp).
    bool rescan();
    // Whether a file is the project's, shared with the others: every text is (the session has
    // it and commits write it), another file only when the commit opened has it or it is a
    // submodule's (commits keep such files as they are and add none). Outside a repository,
    // with nothing shared, every file counts.
    [[nodiscard]] bool partOfProject(const QString &path) const;
    // A peer's update, written by author when known; false if malformed.
    bool applyRemote(QByteArrayView update, const std::optional<Person> &author = std::nullopt);

    // Who last wrote each line of a file (indexes into authorship().people(), -1 for unknown).
    [[nodiscard]] std::vector<int> lineAuthors(const QString &path) const;
    [[nodiscard]] const Authorship &authorship() const { return authorship_; }
    // Starts the margin over from git blame of commit (after it was pushed); lines that
    // differ from it go to addedBy (-1: nobody).
    void refreshAuthorship(const QByteArray &commit, int addedBy = -1);
    [[nodiscard]] int mePerson() const { return mePerson_; }

    // Writes the texts that changed to the folder, and removes deleted ones; throws
    // ProjectError if a file cannot be written.
    void save();
    [[nodiscard]] bool unsaved() const;

  signals:
    // A folder was opened (or opened again): everything about the previous one is gone.
    void opened();
    // A file's text changed by something other than this device's editor (a peer, a merge):
    // editors showing it apply the change.
    void fileChanged(const QString &path, const typstuff::doc::FileChange &change);
    void filesChanged();
    // This device changed the document.
    void editedLocally();
    void saved();
    void unsavedChanged();
    // Who wrote which lines changed (by blame, or by an edit).
    void authorshipChanged();

  private:
    void load(const Binaries &disk);
    void feed(const doc::FileChange &change);
    void feedFiles();
    void useBackendOf(const QString &mainFile);
    [[nodiscard]] QString firstMainCandidate(Backend backend) const;
    void changed(const std::vector<doc::FileChange> &changes, bool local, bool fromEditor,
                 int person);
    void watchFiles();
    bool readChangedFiles();
    bool rescanBinaries(const Binaries &disk);
    void chooseMainFile();
    [[nodiscard]] Origin readOrigin() const;

    typst::WorldOptions options_;
    LatexOptions latexOptions_;
    Backend backend_{Backend::Typst}; // the main file's, once it has one of another language
    document::Compiler compiler_;
    QString folder_;
    std::optional<git::Repository> repository_;
    QString prefix_;
    Origin origin_;
    std::unique_ptr<doc::ProjectDoc> doc_;
    Binaries binaries_;
    doc::Texts onDisk_; // the texts as the folder has them
    doc::Snapshot startSnapshot_;
    Authorship authorship_;
    int mePerson_{-1};
    // Text files changed on disk by other programs become this device's edits.
    QFileSystemWatcher watcher_;
    QTimer settle_; // waits for other programs to finish writing
    QStringList changedOnDisk_;
    doc::ClientInfo me_;
    QString mainFile_;
};

} // namespace typstuff::project
