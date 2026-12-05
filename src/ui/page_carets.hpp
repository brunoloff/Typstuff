#pragma once

#include "document/compiled_document.hpp"
#include "session/live_session.hpp"
#include "text/edit_map.hpp"

#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

#include <functional>
#include <map>
#include <memory>
#include <optional>

namespace typstuff::ui {

// The editor cursors and selections shown on the preview's pages: this device's and those of
// the people in the session, placed by the latest compile.
//   carets: {page, x, top, height (points), exact, mine, name, color (a person colour index)}
//   selections: {page, x, y, width, height (points), mine, color}
class PageCarets : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("The workspace has one")
    Q_PROPERTY(QVariantList carets READ carets NOTIFY caretsChanged)
    Q_PROPERTY(QVariantList selections READ selections NOTIFY caretsChanged)
    // What my file has that the pages do not show yet (typed since they were compiled), and
    // where on them it goes: {path, text, start, end (in the text now), page, x, top, height};
    // empty when the pages show all of it.
    Q_PROPERTY(QVariantMap typedAhead READ typedAhead NOTIFY caretsChanged)

  public:
    explicit PageCarets(session::LiveSession &session, QObject *parent = nullptr);

    [[nodiscard]] QVariantList carets() const { return carets_; }
    [[nodiscard]] QVariantMap typedAhead() const { return typedAhead_; }
    [[nodiscard]] QVariantList selections() const { return selections_; }

    // The editor's cursor and the other end of its selection (UTF-16 positions); passed on to
    // the session.
    Q_INVOKABLE void setCursor(const QString &path, int position, int anchor);
    // The source position nearest a point on a page (points): {path, position, exact, aside},
    // or an empty map when there is none.
    Q_INVOKABLE QVariantMap positionAt(int page, double x, double y) const;
    // Where a position of a file (in its text now) shows, placed by the text the pages were
    // compiled from (for text shown more than once, the first place it is drawn: chosenCaret):
    // {page, x, top, height, exact}, or an empty map.
    Q_INVOKABLE QVariantMap caretAt(const QString &path, int position) const;
    // The same, for text shown on several pages (a table's repeated header): the place on the
    // page nearest nearPage.
    Q_INVOKABLE QVariantMap caretNear(const QString &path, int position, int nearPage) const;
    // A page's height in points, or 0 when there is no such page.
    Q_INVOKABLE double pageHeight(int page) const;
    // The equation a position of a file is strictly inside, as last compiled: {start, end,
    // block}, or an empty map.
    Q_INVOKABLE QVariantMap equationAt(const QString &path, int position) const;
    // The first page showing anything of the call around a position (a slide that shows only
    // an image, say), as last compiled; -1 when nothing of it shows.
    Q_INVOKABLE int pageAt(const QString &path, int position) const;
    // The link a position is strictly inside, as last compiled: {start, end, targetStart,
    // targetEnd, bodyStart, bodyEnd} (no body positions for a link without text), or an empty map.
    Q_INVOKABLE QVariantMap linkAt(const QString &path, int position) const;
    // Where the element labelled name starts showing, as last compiled: {path, position}, or an
    // empty map.
    Q_INVOKABLE QVariantMap labelPlace(const QString &name) const;
    // Where the UTF-16 range [from, to) of a file shows, as a selection would be drawn:
    // [{page, x, y, width, height}] in points.
    Q_INVOKABLE QVariantList areasOf(const QString &path, int from, int to) const;
    // The pages to place on, or null to show none (a past commit is shown).
    void setResult(std::shared_ptr<document::CompiledDocument> result);
    // A position of a file now, on the pages (in the text they were compiled from, with its
    // errors shown as code maybe); and a place on the pages, now.
    [[nodiscard]] int compiledPosition(const QString &path, int position) const;
    [[nodiscard]] int currentPosition(const QString &path, int position) const;
    // The name on my cursor when it is shown.
    void setMyName(const QString &name);
    // The text of a file now (the cursors' positions are in it), for placing them on pages
    // compiled from an earlier text: just after typing, before the compile catches up.
    void setTextSource(std::function<std::optional<QString>(const QString &)> textOf);

  signals:
    void caretsChanged();

  private:
    struct Cursor {
        QString path;
        int position{-1};
        int anchor{-1};
    };
    void refresh();
    void refreshSoon();
    void place(const Cursor &cursor, const QVariantMap &who, QVariantList &carets,
               QVariantList &selections) const;
    // A file's real text as the pages were compiled from it, and now; none without both.
    [[nodiscard]] std::optional<std::pair<QString, QString>> textsOf(const QString &path) const;
    // What the pages were compiled from: the real text, and what was inserted in it to show its
    // errors as code (nothing when it compiled). None for a file the compile did not have.
    struct CompiledText {
        QString real;
        std::vector<text::Inserted> inserted;
    };
    [[nodiscard]] const CompiledText *compiledText(const QString &path) const;

    session::LiveSession &session_;
    std::shared_ptr<document::CompiledDocument> result_;
    Cursor mine_;
    QString myName_;
    std::function<std::optional<QString>(const QString &)> textOf_;
    mutable std::map<QString, std::optional<CompiledText>> compiledTexts_; // of result_, as asked for
    QVariantList carets_;
    QVariantList selections_;
    QVariantMap typedAhead_;
    [[nodiscard]] QVariantMap findTypedAhead() const;
    QTimer refreshTimer_;
};

// Of the places a position shows (found, not empty), the one to show it at: where its text is
// drawn (exact) before where only the text nearest it is (beamer draws a frame's text on its
// step pages, the title page holding none of it), then the nearest to page nearPage (-1: any).
[[nodiscard]] const document::Caret &chosenCaret(const std::vector<document::Caret> &found,
                                                 int nearPage);
// The places a cursor is drawn at: where its text is drawn when it is drawn anywhere, else
// every place found.
[[nodiscard]] std::vector<document::Caret> drawnCarets(std::vector<document::Caret> found);

} // namespace typstuff::ui
