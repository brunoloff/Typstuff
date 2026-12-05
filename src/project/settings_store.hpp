#pragma once

#include <QJsonObject>
#include <QString>

#include <optional>

#include <vector>

namespace typstuff::project {

// What the user chose in Settings, kept as settings.json in the data folder. Empty network
// fields mean typstuff's defaults; environment variables still take precedence over them.
struct Settings {
    QString name;  // empty: git's user.name
    QString email; // empty: git's user.email
    int editorFontSize{14};
    int scrollSpeed{100}; // the source's scrolling, in percent: a wheel's notch is 4 lines at 100
    bool smoothScrolling{false}; // a wheel's notch glides to its place rather than jumping
    bool wrapLines{true};
    bool closeBrackets{true}; // typing an opening bracket or quote types its closer too
    bool spellCheck{true};    // misspelt words underlined, when a dictionary is installed
    bool authorMargin{true};
    bool cursorNames{true};
    bool cursorsInPages{true}; // editor cursors drawn on the preview's pages
    bool oneSide{false};       // show only the side where the cursor is active
    bool singlePage{false};    // the pages one at a time, each fitted to the view (for slides)
    bool pageStrip{true};      // one page at a time: a strip of the pages' thumbnails above
    bool pagesWindow{false};   // the pages in a window of their own
    int autosaveSeconds{30};
    int quietSeconds{60};
    bool pushOnQuit{true};
    QString bootstrap;
    QString discovery;
    QString stun;
    QString turn;
    bool systemFonts{true};
    bool allowDownloads{true};
    QString aiTool{QStringLiteral("claude")}; // the AI assistant's tool: "claude" or "custom"
    QString aiCommand; // the custom tool's command: {prompt} and {mcp_config} filled in
    // Claude Code's model ("sonnet", "opus", "haiku", or a full model name); "" for its own
    // default.
    QString aiModel{QStringLiteral("sonnet")};
    bool listHintShown{false}; // the hint after the list button's first list ("Enter splits…")
    int sidePanelWidth{240};   // the side panel's width (Files, Outline, Search, Style, History)
    bool bugReports{false}; // the Record button for bug reports (docs/bug-reports.md)
    // LaTeX: the engine of a document naming none ("pdflatex" or "xelatex"), the folder holding
    // TeX Live's programs ("" for the PATH's), and Shelf's packages without TeX Live.
    QString latexProgram{QStringLiteral("pdflatex")};
    QString texLivePath;
    bool shelfDownloads{true};
    bool boxWarnings{false}; // TeX's overfull and underfull box warnings listed with the others
    bool operator==(const Settings &) const = default;
};

// Fields missing from the file take their values from defaults.
[[nodiscard]] Settings loadSettings(const QString &folder, const Settings &defaults = {});
// Throws std::runtime_error if the file cannot be written.
void saveSettings(const QString &folder, const Settings &settings);
// The settings as settings.json holds them.
[[nodiscard]] QJsonObject settingsJson(const Settings &settings);

struct RecentProject {
    QString path;
    qint64 opened{0}; // seconds since the epoch
    bool operator==(const RecentProject &) const = default;
};

// The projects opened lately, newest first (at most ten).
[[nodiscard]] std::vector<RecentProject> loadRecents(const QString &folder);
void rememberRecent(const QString &folder, const QString &path, qint64 when);
void forgetRecent(const QString &folder, const QString &path);

// The main file chosen for a project folder (kept in the data folder's projects.json), or ""
// when none was chosen.
[[nodiscard]] QString loadMainFile(const QString &folder, const QString &project);
// Throws std::runtime_error if the file cannot be written.
void saveMainFile(const QString &folder, const QString &project, const QString &mainFile);

// Where someone was editing a project when they last left it: the file, the cursor's UTF-16
// position in it, and the side the cursor was active on ("source" or "page").
struct EditingPlace {
    QString file;
    int position{0};
    QString side{QStringLiteral("source")};
    bool operator==(const EditingPlace &) const = default;
};
// The place kept for a project folder (in projects.json), or nullopt if none was kept.
[[nodiscard]] std::optional<EditingPlace> loadPlace(const QString &folder, const QString &project);
// Throws std::runtime_error if the file cannot be written.
void savePlace(const QString &folder, const QString &project, const EditingPlace &place);

} // namespace typstuff::project
