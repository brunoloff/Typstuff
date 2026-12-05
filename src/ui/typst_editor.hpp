#pragma once

#include "doc/project_doc.hpp"
#include "ui/file_undo.hpp"

#include <QObject>
#include <QPointer>
#include <QQuickTextDocument>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

namespace typstuff::ui {

class TypstHighlighter;
class Workspace;

// Binds a text editor's document to one file of the workspace's project: what is typed goes
// into the project, and what peers change comes into the editor, keeping its cursor in place.
// It also colours Typst's syntax.
class TypstEditor : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickTextDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    Q_PROPERTY(QString path READ path WRITE setPath NOTIFY pathChanged)
    // The file's language as QML reads it (language_map.hpp): its marks and features.
    Q_PROPERTY(QVariantMap language READ language NOTIFY pathChanged)
    // Whether the project has a text file at path: nothing is typed into one it has not (a
    // package's file, a file just removed).
    Q_PROPERTY(bool hasText READ hasText NOTIFY hasTextChanged)
    // The margin's colour for each line ("" where nobody is known to have written it).
    Q_PROPERTY(QVariantList lineColors READ lineColors NOTIFY lineColorsChanged)
    // Merge conflicts in this file: [{start, end, line, oursLabel, ours, theirsLabel, theirs}].
    Q_PROPERTY(QVariantList conflicts READ conflicts NOTIFY conflictsChanged)

  public:
    explicit TypstEditor(QObject *parent = nullptr);
    ~TypstEditor() override;

    [[nodiscard]] QQuickTextDocument *document() const { return document_; }
    void setDocument(QQuickTextDocument *document);
    [[nodiscard]] QString path() const { return path_; }
    [[nodiscard]] QVariantMap language() const;
    [[nodiscard]] bool hasText() const { return hasText_; }
    void setPath(const QString &path);

    // Replaces [from, to) with a completion in Typst's snippet syntax; returns where the
    // cursor goes: the first placeholder, or the end.
    Q_INVOKABLE int applyCompletion(int from, int to, const QString &snippet);
    // Settles conflict number index with "ours", "theirs" or "both"; the change goes to everyone.
    Q_INVOKABLE void resolveConflict(int index, const QString &choice);
    // Replaces [from, to) with text in one edit (the source lens's typing), so that no compile
    // sees the text half replaced.
    Q_INVOKABLE void replaceRange(int from, int to, const QString &text);
    // The toolbar: the styles at a position, worked out off the interface thread (a long text
    // takes a while to parse) and given by stylesFound ({mode: "markup" | "math" | "code" |
    // "raw", bold, italic, ..., heading, list}; only for the latest request), and a command
    // applied to the selection [start, end) in one edit, giving the selection to make afterwards
    // ({start, end}, or an empty map when the command does not apply there). Commands: bold,
    // italic, underline, strike, highlight, code, superscript, subscript, math, displayMath,
    // link, footnote, paragraph, heading1 to heading3, bullet, numbered, quote.
    Q_INVOKABLE void requestStyles(int position);
    Q_INVOKABLE QVariantMap format(const QString &command, int start, int end);
    // The preview's cards: what a position is in (typst::inspectAt), the calls that draw
    // nothing (typst::spacersOf) and the set rules (typst::setRulesOf), in the text as it is in
    // the editor now.
    Q_INVOKABLE QVariantMap inspect(int position) const;
    Q_INVOKABLE QVariantList spacers() const;
    Q_INVOKABLE QVariantList setRules() const;
    // A LaTeX file's preamble settings (latex::preambleSettings); none for another file.
    Q_INVOKABLE QVariantList preambleSettings() const;
    // The link a position is strictly inside, in the editor's text now (typst::linkIn), so
    // that the link card never works from a compile that is a keystroke behind.
    Q_INVOKABLE QVariantMap linkAt(int position) const;
    // The find bar's matches of query in the editor's text now: [{start, end}], at most 1000.
    // Options as Workspace.search's: {matchCase, wholeWord}.
    Q_INVOKABLE QVariantList find(const QString &query, const QVariantMap &options) const;
    // Replaces the matches of query at [{path, position}] with replacement, as edits that go to
    // everyone: those in this file as one step to undo, those in another file as a step it
    // brings back when shown. A match the text no longer has is left. Returns how many were.
    Q_INVOKABLE int replaceMatches(const QVariantList &matches, const QString &query,
                                   const QString &replacement, const QVariantMap &options);
    // Line and column (from 1) of a position: {line, column}.
    Q_INVOKABLE QVariantMap lineColumn(int position) const;

    [[nodiscard]] QVariantList lineColors() const { return lineColors_; }
    [[nodiscard]] QVariantList conflicts() const { return conflicts_; }

  signals:
    void documentChanged();
    void pathChanged();
    // Another file is about to be loaded: the text changes (its undo steps read back, then the
    // other file's text) before pathChanged; positions in this text are no longer good.
    void pathChanging();
    void hasTextChanged();
    void lineColorsChanged();
    void conflictsChanged();
    void stylesFound(const QVariantMap &styles);

  private:
    void load();
    void typed();
    void remoteChange(const QString &path, const typstuff::doc::FileChange &change);
    [[nodiscard]] QString editorText() const;
    void observeViewport();
    void redraw();
    void redrawAll();
    [[nodiscard]] QTextDocument *textDocument() const;
    void refreshMarks();

    int revision_{-1};     // the document revision last sent to the project
    int stylesRequest_{0}; // the latest styles request; earlier answers are dropped
    QPointer<QQuickTextDocument> document_;
    QString path_;
    QString shadow_; // the text as the project last had it
    bool applying_{false};
    bool loaded_{false}; // a file came in: the next redraw drops all that was drawn
    bool hasText_{false};
    TypstHighlighter *highlighter_{nullptr};
    QMetaObject::Connection contents_;
    QVariantList lineColors_;
    QVariantList conflicts_;
    QTimer marks_; // the margin and conflicts follow edits a moment later
    FileUndo undo_; // the undo steps of the files not shown
};

// Expands Typst's completion snippets: "${name}" becomes "name", "${}" nothing. Sets *cursor
// to the first placeholder's position, or the end.
[[nodiscard]] QString expandSnippet(const QString &snippet, qsizetype *cursor);

} // namespace typstuff::ui
