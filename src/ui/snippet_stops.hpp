#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickTextDocument>
#include <QTextCursor>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

#include <vector>

class QTextDocument;

namespace typstuff::ui {

// The places to fill in a snippet just inserted (a new slide's title, then its body), for Tab to
// go to one after the other. Each is kept as a text cursor, so that it stays on its text while
// the text before it changes (the title typed, a peer's edit); they go when the cursor leaves
// the snippet, when the last is reached, or when another file is loaded (clear()).
class SnippetStops : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickTextDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)

  public:
    explicit SnippetStops(QObject *parent = nullptr);

    [[nodiscard]] QQuickTextDocument *document() const { return document_; }
    void setDocument(QQuickTextDocument *document);
    // The text itself (the tests' document; QML sets document).
    void setTextDocument(QTextDocument *text);
    [[nodiscard]] int count() const { return static_cast<int>(stops_.size()); }

    // The stops after the one the cursor goes to first, [{start, end}] in the text now, of a
    // snippet that spans [from, to).
    Q_INVOKABLE void set(const QVariantList &stops, int from, int to);
    // The next stop where it is now, {start, end}, taken off the list; an empty map when there
    // is none, or when position (the cursor) has left the snippet (the stops all go then).
    Q_INVOKABLE QVariantMap next(int position);
    Q_INVOKABLE void clear();

  signals:
    void documentChanged();
    void countChanged();

  private:
    QPointer<QQuickTextDocument> document_;
    QPointer<QTextDocument> text_;
    std::vector<QTextCursor> stops_; // each selects its stop's text (anchor at its start)
    QTextCursor span_;               // the snippet, selected
};

} // namespace typstuff::ui
