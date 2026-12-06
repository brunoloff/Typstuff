#pragma once

#include "project/project.hpp"
#include "session/live_session.hpp"
#include "session/scribe.hpp"
#include "text/outline.hpp"
#include "text/search.hpp"
#include "ui/ai_assistant.hpp"
#include "ui/app_settings.hpp"
#include "ui/bug_recorder.hpp"
#include "ui/dev_reload.hpp"
#include "ui/history_model.hpp"
#include "ui/page_carets.hpp"
#include "ui/page_images.hpp"
#include "ui/page_model.hpp"
#include "ui/spell_check.hpp"
#include "ui/updater.hpp"

#include <QObject>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

#include <memory>

class QQmlEngine;
class QJSEngine;

namespace typstuff::ui {

// The Typst engine's options from the settings: fonts, and packages cached in the data folder.
[[nodiscard]] typst::WorldOptions worldOptions(const QString &dataFolder,
                                               const project::Settings &settings);
// A search's options from QML: {matchCase, wholeWord} (each false when missing).
[[nodiscard]] text::SearchOptions searchOptions(const QVariantMap &options);

// The open project, for the interface: its files, the preview's pages, the diagnostics, and
// what can be done with them. One per application (Workspace in QML).
class Workspace : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool isOpen READ isOpen NOTIFY opened)
    Q_PROPERTY(QString folder READ folder NOTIFY opened)
    Q_PROPERTY(QString title READ title NOTIFY opened)
    Q_PROPERTY(QStringList files READ files NOTIFY filesChanged)
    // Files that are not edited as text (images, fonts), for the file list.
    Q_PROPERTY(QStringList otherFiles READ otherFiles NOTIFY filesChanged)
    Q_PROPERTY(QString mainFile READ mainFile WRITE setMainFile NOTIFY filesChanged)
    // The document's language and its engine's capabilities, as QML reads them (language_map.hpp).
    Q_PROPERTY(QVariantMap language READ language NOTIFY filesChanged)
    Q_PROPERTY(QVariantList diagnostics READ diagnostics NOTIFY diagnosticsChanged)
    // TeX's box warnings in the last compile (document::isBoxWarning), listed in diagnostics
    // only when Settings' boxWarnings says so.
    Q_PROPERTY(int boxWarningCount READ boxWarningCount NOTIFY diagnosticsChanged)
    Q_PROPERTY(QString compileStatus READ compileStatus NOTIFY compileStatusChanged)
    // What a slow compile under way does ("Rebuilding everything…"); empty otherwise.
    Q_PROPERTY(QString compileNote READ compileNote NOTIFY compileStatusChanged)
    Q_PROPERTY(PageModel *pages READ pages CONSTANT)
    Q_PROPERTY(bool unsaved READ unsaved NOTIFY unsavedChanged)
    Q_PROPERTY(QString message READ message NOTIFY messageChanged)
    Q_PROPERTY(typstuff::session::LiveSession *session READ session CONSTANT)
    Q_PROPERTY(typstuff::session::Scribe *scribe READ scribe CONSTANT)
    Q_PROPERTY(typstuff::ui::HistoryModel *history READ history CONSTANT)
    Q_PROPERTY(typstuff::ui::PageCarets *carets READ carets CONSTANT)
    // This version, and newer ones from the project's releases (installed in place for an
    // AppImage).
    Q_PROPERTY(typstuff::update::Updater *updater READ updater CONSTANT)
    Q_PROPERTY(typstuff::ui::AiAssistant *ai READ ai CONSTANT)
    Q_PROPERTY(typstuff::ui::AppSettings *settings READ settings CONSTANT)
    Q_PROPERTY(typstuff::ui::SpellCheck *spelling READ spelling CONSTANT)
    // Bug reports: recording what goes wrong (docs/bug-reports.md).
    Q_PROPERTY(typstuff::ui::BugRecorder *bugs READ bugs CONSTANT)
    // A development build's offer to reload itself when built again.
    Q_PROPERTY(typstuff::ui::DevReload *reload READ reload CONSTANT)
    Q_PROPERTY(QString branch READ branch NOTIFY opened)
    Q_PROPERTY(QString repositoryName READ repositoryName NOTIFY opened)
    Q_PROPERTY(QVariantList outline READ outline NOTIFY outlineChanged)
    Q_PROPERTY(QVariantList recents READ recents NOTIFY recentsChanged)
    Q_PROPERTY(QString busyMessage READ busyMessage NOTIFY busyChanged)
    Q_PROPERTY(QString previewing READ previewing NOTIFY previewingChanged)
    Q_PROPERTY(int errorCount READ errorCount NOTIFY compiled)
    // The pages show the text now, its errors set as marked code (it did not compile as it is).
    Q_PROPERTY(bool errorsShownAsCode READ errorsShownAsCode NOTIFY compiled)
    // Whether this build compiles LaTeX (TYPSTUFF_LATEX): Settings shows LaTeX's page then.
    Q_PROPERTY(bool latexEngine READ latexEngine CONSTANT)
    // Where this build's source is (report::sourceUrl): the About box's, as the AGPL asks.
    Q_PROPERTY(QString sourceUrl READ sourceUrl CONSTANT)
    Q_PROPERTY(int compileMs READ compileMs NOTIFY compiled)

  public:
    // dataFolder holds the settings, recent projects, session secrets and package cache.
    Workspace(const QString &dataFolder, const session::DeviceKeys &keys,
              QObject *parent = nullptr);
    ~Workspace() override;

    // QML's instance: the one main() made.
    static Workspace *create(QQmlEngine *qml, QJSEngine *js);
    static void setInstance(Workspace *workspace);
    [[nodiscard]] std::shared_ptr<PageSource> pageSource() const { return pageSource_; }

    [[nodiscard]] project::Project &project() { return *project_; }

    [[nodiscard]] bool isOpen() const { return !project_->folder().isEmpty(); }
    [[nodiscard]] QString folder() const { return project_->folder(); }
    [[nodiscard]] QString title() const;
    [[nodiscard]] QStringList files() const { return project_->paths(); }
    [[nodiscard]] QStringList otherFiles() const;
    [[nodiscard]] QString mainFile() const { return project_->mainFile(); }
    [[nodiscard]] QVariantMap language() const;
    void setMainFile(const QString &path);
    [[nodiscard]] QVariantList diagnostics() const { return diagnostics_; }
    [[nodiscard]] int boxWarningCount() const { return boxWarningCount_; }
    [[nodiscard]] QString compileStatus() const { return compileStatus_; }
    [[nodiscard]] QString compileNote() const { return compileNote_; }
    [[nodiscard]] bool errorsShownAsCode() const { return latest_ && !latest_->marked().empty(); }
    [[nodiscard]] static bool latexEngine();
    [[nodiscard]] static QString sourceUrl();
    [[nodiscard]] PageModel *pages() { return &pages_; }
    [[nodiscard]] bool unsaved() const { return project_->unsaved(); }
    [[nodiscard]] QString message() const { return message_; }
    [[nodiscard]] session::LiveSession *session() { return session_.get(); }
    [[nodiscard]] session::Scribe *scribe() { return scribe_.get(); }
    [[nodiscard]] HistoryModel *history() { return history_.get(); }
    [[nodiscard]] PageCarets *carets() { return carets_.get(); }
    [[nodiscard]] update::Updater *updater() { return updater_.get(); }
    [[nodiscard]] AiAssistant *ai() { return ai_.get(); }
    [[nodiscard]] AppSettings *settings() { return settings_.get(); }
    [[nodiscard]] SpellCheck *spelling() { return spelling_.get(); }
    [[nodiscard]] BugRecorder *bugs() { return bugs_.get(); }
    [[nodiscard]] DevReload *reload() { return reload_.get(); }
    [[nodiscard]] QString branch() const;
    [[nodiscard]] QString repositoryName() const;
    [[nodiscard]] QVariantList outline() const { return outline_; }
    [[nodiscard]] QVariantList recents() const;
    [[nodiscard]] QString busyMessage() const { return busyMessage_; }
    [[nodiscard]] QString previewing() const { return previewing_; }
    [[nodiscard]] int errorCount() const;
    [[nodiscard]] int compileMs() const { return static_cast<int>(lastCompileMs_); }

    Q_INVOKABLE bool openFolder(const QString &folderOrUrl);
    // A new project in an empty (or new) folder (~/ is the home folder): kind's starter ("typst",
    // "latex-article", project/starter.hpp) written there, then opened; false, with a message, when
    // it cannot be.
    Q_INVOKABLE bool newProject(const QString &folderOrUrl, const QString &kind);
    // The preview's pages on screen now, so that they are drawn first.
    Q_INVOKABLE void showingPages(int first, int last);
    Q_INVOKABLE bool newFile(const QString &path);
    // A file's language, as QML reads it (language_map.hpp).
    Q_INVOKABLE QVariantMap languageOf(const QString &path) const;
    // Whether a file can be compiled as the document (a Typst file, a LaTeX one with a class).
    Q_INVOKABLE bool canBeMainFile(const QString &path) const {
        return project_->canBeMainFile(path);
    }
    // A new folder in the project (made on disk; shown while empty, as git keeps no empty
    // folders). False, with a message, if the path is not a new folder inside the project.
    Q_INVOKABLE bool newFolder(const QString &path);
    // Closes the open project, as quitting would (saved, and pushed first if settings say so),
    // leaving its session: back to the welcome screen.
    Q_INVOKABLE void closeProject();
    // The Files panel's tree, without the contents of the folders in collapsed:
    // [{path, name, depth, folder, open, submodule, outside}], folders first; outside: a file
    // that is not part of the project (not shared: an exported PDF).
    Q_INVOKABLE QVariantList fileTree(const QStringList &collapsed) const;
    // Whether the latest compile read the file at path (true when there is no compile to ask:
    // nothing is known against it).
    Q_INVOKABLE bool compileUses(const QString &path) const;
    // Where the person was editing the open project, kept for the next time it opens: the
    // file, the cursor's position in it and the active side ("source" or "page").
    Q_INVOKABLE void rememberPlace(const QString &file, int position, const QString &side);
    // That place, as {file, position, side}, or an empty map when none was kept (or its file
    // is gone).
    Q_INVOKABLE QVariantMap lastPlace() const;
    // A message for the person, shown as the workspace's own are.
    Q_INVOKABLE void notify(const QString &text) { showMessage(text); }
    // An image for a figure: its path in the project, copied into images/ when it is outside
    // the folder; "" (with a message) when it cannot be.
    Q_INVOKABLE QString importImage(const QUrl &file);
    // The folder TeX Live's `tex` is found in: chosen when it holds it, else the PATH's; "" for
    // none (LaTeX then uses Shelf's packages, where allowed).
    Q_INVOKABLE static QString texLiveIn(const QString &chosen);
    Q_INVOKABLE bool removeFile(const QString &path);
    // The Files panel's refresh: the folder read again for files other programs added,
    // changed or removed. Returns whether it found any.
    Q_INVOKABLE bool rescanFolder() { return project_->rescan(); }
    Q_INVOKABLE bool save();
    // Ctrl+S: saves to the folder, and has the scribe commit and push.
    Q_INVOKABLE void saveAndPush();
    // The same, with the commit messages the Save and push popover was given.
    Q_INVOKABLE void saveAndPushWith(const QVariantMap &messages);
    // Before quitting: saves, and gives the scribe up to `timeout` to push what is left.
    void finish(std::chrono::milliseconds timeout);
    Q_INVOKABLE void exportPdf(const QUrl &file);
    // A click on a page, in points from its top left: the editor is asked to show the source.
    Q_INVOKABLE void jumpFromClick(int page, double x, double y);
    // A click on text that a function defined in another file draws (a cetz drawing's label
    // made in figures.typ), while editorPath is edited and shows on that page: the call in
    // editorPath that draws it, found between editorPath's text above and below the click,
    // {position (in the call), name, definitionPath, definitionPosition}; else an empty map.
    Q_INVOKABLE QVariantMap drawingAt(int page, double x, double y, const QString &editorPath) const;
    // Asks for completions; they arrive through completionsReady.
    Q_INVOKABLE void complete(const QString &path, int position, bool explicitRequest);
    // Asks where the item at a position is defined; the answer arrives through
    // definitionFound: {kind: "place", path, start, end}, {kind: "file", path},
    // {kind: "std", name}, or empty when there is none.
    Q_INVOKABLE void findDefinition(const QString &path, int position);
    // Every `<name>` and `@name` in the project's text files: [{path, position, line, context,
    // definition}], the label itself first, then its file's references in order, then other files'.
    Q_INVOKABLE QVariantList labelReferences(const QString &name) const;
    // The line (from 1) a position of a file is on; 0 for a file the project does not have.
    Q_INVOKABLE int lineOf(const QString &path, int position) const;
    Q_INVOKABLE void dismissMessage();
    Q_INVOKABLE void copyToClipboard(const QString &text);
    // Project-wide search: [{path, position, line, preview, matchStart, matchLength, onLine}],
    // the matches in the file `first` (the one being edited) first. Options: {matchCase,
    // wholeWord, everyMatch} (one per line, onLine counting those on it, unless everyMatch,
    // which lists up to 1000, for replacing).
    Q_INVOKABLE QVariantList search(const QString &query, const QString &first = {},
                                    const QVariantMap &options = {}) const;
    // What replacement becomes in place of match when case is not matched (the replace
    // preview shows it): text::caseLike.
    Q_INVOKABLE QString caseLike(const QString &match, const QString &replacement) const;
    // How many matches each file has: {path: count}, for the files with some.
    Q_INVOKABLE QVariantMap searchCounts(const QString &query,
                                         const QVariantMap &options = {}) const;
    // Clones a repository into folder and opens it; with an invite code, joins its session.
    Q_INVOKABLE void cloneAndOpen(const QString &url, const QString &folder,
                                  const QString &code = {});
    // Joins with an invite code: opens folder if it is a project, else clones the repository
    // the code names into it. False (with a message) if the code is not one.
    Q_INVOKABLE bool joinWithCode(const QString &code, const QString &folder);
    // Where a new clone of url goes by default: ~/typstuff/<name>.
    Q_INVOKABLE QString defaultCloneFolder(const QString &urlOrCode) const;
    // How a peer's base commit relates to ours, for the Share dialog ("" when the same).
    Q_INVOKABLE QString describeBase(const QString &base) const;
    // Shows the document as of a commit in the preview, until exitPreview.
    Q_INVOKABLE void previewCommit(const QString &hash);
    Q_INVOKABLE void exitPreview();
    Q_INVOKABLE void forgetRecent(const QString &path);
    // The preview's cards. The entries of the project's .bib files: [{key, type, title, author,
    // year, path}].
    Q_INVOKABLE QVariantList bibEntries() const;
    // Renames a label and every reference to it in the project's Typst files. The edits for
    // the file the editor shows (editorPath) are returned, [{start, end, text}] from last to
    // first, for the editor to make; the other files are changed here. Empty, with a message,
    // when a name cannot be a label.
    Q_INVOKABLE QVariantList renameLabel(const QString &from, const QString &to,
                                         const QString &editorPath);
    // The labels of the latest compile, worked out off the interface thread; they arrive
    // through labelsReady: [{name, reading ("Table 3"; "" when not numbered), text (a
    // caption, a heading's title)}], in the document's order.
    Q_INVOKABLE void requestLabels();
    // What an article's inserts need to know of the project: {theorems: the names of theorem
    // functions it defines ("theorem", "lemma", ...), helpers: how those defined as functions
    // of its own are called ({name: {before, kind, capitalKind, referable, named}}, text::TheoremHelper),
    // equationNumbering: whether equations are numbered, bibliography: the .bib file a
    // #bibliography reads ("" for none), bibFiles}.
    Q_INVOKABLE QVariantMap articleSetup() const;
    // A LaTeX project's typstuff.sty, which its AI requests (\ai{…}) need, written beside its
    // main file where the project has none: true when it is there.
    Q_INVOKABLE bool provideLatexAiPackage();
    // A new entry ({type, key, author, title, year, and journal, booktitle, publisher, pages
    // when given}) appended to the bibliography file (the
    // one #bibliography reads, else `file`, made when new; then #bibliography is added at the
    // end of the main file). Returns {path: the .bib file, edits: [{start, end, text}]: the
    // edits to the file the editor shows (editorPath), for the editor to make, elsewhere: those
    // made here ([{path, at, text}], or {path, made: true} for a file made), for takeBack}; or,
    // when the entry cannot be added, {error, field}: what is wrong and the form's field for it
    // ("author", "key" or "file": no key and no author to make one, a key that cannot be one
    // or is in use, no .bib file).
    Q_INVOKABLE QVariantMap addBibEntry(const QVariantMap &entry, const QString &file,
                                        const QString &editorPath);
    // Undoes addBibEntry's edits made elsewhere (its result's `elsewhere`): each text taken out
    // where it went if it is still there, a file made removed. False if any was not.
    Q_INVOKABLE bool takeBack(const QVariantList &elsewhere);
    // Which screen to show first, for screenshots (TYPSTUFF_SCREEN).
    Q_INVOKABLE QString startupScreen() const;
    // A session code to join at startup, for trying (TYPSTUFF_JOIN).
    Q_INVOKABLE QString startupJoinCode() const;

  signals:
    // A PDF of so many pages was written there (Export PDF), for saying so.
    void pdfExported(const QString &path, int pages);
    // Another project is about to replace the open one, or it is about to close.
    void aboutToOpen();
    void opened();
    void filesChanged();
    void compiled();
    // Also on a compile, and when a compile's late warnings come.
    void diagnosticsChanged();
    // Also on a compile, and when a slow one starts (what it does).
    void compileStatusChanged();
    void unsavedChanged();
    void messageChanged();
    void jumpTo(const QString &path, int position);
    // Where a click on the pages put the cursor (the views keep still, unlike a jump); onText
    // when the click was on text, not beside it (the nearest place, or what drew a shape).
    void clickedTo(const QString &path, int position, bool onText);
    void completionsReady(const QString &path, int position, int from, const QVariantList &items);
    void labelsReady(const QVariantList &labels);
    void definitionFound(const QString &path, int position, const QVariantMap &definition);
    void outlineChanged();
    void recentsChanged();
    void busyChanged();
    void previewingChanged();

  private:
    void showMessage(const QString &text);
    void applySettings();
    void refreshOutline();
    void showOutline(const std::vector<text::OutlineEntry> &entries);
    void setBusy(const QString &message);
    void takeResult(const std::shared_ptr<document::CompiledDocument> &result, qint64 milliseconds);
    void takeLateDiagnostics(const std::shared_ptr<document::CompiledDocument> &result,
                             const std::vector<document::Diagnostic> &diagnostics);
    void showDiagnostics(const std::vector<document::Diagnostic> &diagnostics);
    [[nodiscard]] QVariantMap describe(const document::Diagnostic &diagnostic) const;
    // Whether completions include labels; then completionItems gives each label's reading
    // ("Equation 2"; for a key of the project's .bib files its authors and year, "Knuth 1968",
    // its title the detail).
    [[nodiscard]] static bool offersLabels(const document::Completions &completions);
    [[nodiscard]] QVariantList
    completionItems(const document::Completions &completions,
                    const std::vector<document::LabelReading> &readings) const;
    // A new bibliography entry's edits: those for the editor to make ({start, end, text}) and
    // those made here ({path, at, text}).
    struct BibEdits {
        QVariantList editor;
        QVariantList elsewhere;
    };
    // An edit of a file: made here, or returned for the editor's file.
    void editOrReturn(const QString &path, qsizetype at, const QString &text,
                      const QString &editorPath, BibEdits &edits);
    // The main file's list of references reading target (a .bib), for a project with none:
    // Typst's #bibliography, LaTeX's \bibliography (or biblatex's).
    void addBibliography(const doc::Texts &texts, const QString &target, const QString &editorPath,
                         BibEdits &edits);
    [[nodiscard]] bool latexDocument() const;
    // drawingAt for a LaTeX document: a click above the text nearest it in a figure goes to the
    // figure's \includegraphics or tikzpicture (the pages' images have no source of their own).
    [[nodiscard]] QVariantMap latexDrawingAt(std::size_t page, double x, double y,
                                             const QString &editorPath) const;
    [[nodiscard]] QVariantMap definitionMap(const std::optional<document::Definition> &found) const;

    std::unique_ptr<project::Project> project_;
    std::unique_ptr<session::LiveSession> session_;
    std::unique_ptr<session::Scribe> scribe_;
    std::unique_ptr<AppSettings> settings_;
    std::unique_ptr<HistoryModel> history_;
    std::unique_ptr<PageCarets> carets_;
    std::unique_ptr<update::Updater> updater_;
    std::unique_ptr<AiAssistant> ai_;
    std::unique_ptr<SpellCheck> spelling_;
    std::unique_ptr<document::Compiler> pastCompiler_; // the preview of a past commit
    std::unique_ptr<BugRecorder> bugs_;
    std::unique_ptr<DevReload> reload_;
    QTimer outlineTimer_;
    int outlineRequest_{0};
    QVariantList outline_;
    QString busyMessage_;
    QString previewing_;
    QStringList newFolders_; // folders made here, shown in the tree even while empty
    QString dataFolder_;
    qint64 lastCompileMs_{0};
    std::shared_ptr<PageSource> pageSource_ = std::make_shared<PageSource>();
    std::shared_ptr<document::CompiledDocument> latest_;
    // The latest compile of the main file, pages or not: whose late warnings are still news.
    std::shared_ptr<document::CompiledDocument> lastCompiled_;
    PageModel pages_;
    QVariantList diagnostics_;
    std::vector<document::Diagnostic> shownFrom_; // the compile's, before the box warnings' filter
    int boxWarningCount_{0};
    QString compileStatus_;
    QString compileNote_;
    QString message_;
    doc::ClientInfo localMe_; // from git's configuration
    doc::ClientInfo me_;      // with the settings' name and email
};

} // namespace typstuff::ui
