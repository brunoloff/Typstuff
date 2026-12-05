#pragma once

#include "language/language.hpp"
#include "typst/typst_world.hpp"

#include <QPointer>
#include <QQuickTextDocument>
#include <QTextDocument>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

#include <vector>

namespace typstuff::ui {

// Colours a language's syntax tags (Typst's, by default). Typst's markup, code and math depend on
// what came before, so the whole text is parsed again shortly after each change; meanwhile the
// colours follow the edit and the edited lines are recoloured from them. Only the lines whose
// colours changed are recoloured, by setting their formats directly and telling the text view once
// for all of them: Qt's QSyntaxHighlighter tells it line by line, which in a long text takes
// seconds.
class TypstHighlighter : public QObject {
    Q_OBJECT

  public:
    explicit TypstHighlighter(QTextDocument *document);
    // The language the text is read in from now on (it is parsed again when that changes).
    void setLanguage(const language::Language &language);

  signals:
    // A parse's colours were put on lines: the text item showing the document must draw them
    // (see redrawText), as Qt's does not always for colours alone.
    void recoloured();

  private:
    void changed(int position, int removed, int added);
    void reparse();
    // Takes a parse's colours, recolouring the lines whose colours changed.
    void apply(std::vector<document::Highlight> fresh);
    // Recolours the lines from the one at `from` to the one at `to` (text positions).
    void recolour(qsizetype from, qsizetype to);
    QPointer<QTextDocument> document_;
    const language::Language *language_{&language::typstLanguage()};
    std::vector<document::Highlight> highlights_;
    QTimer reparse_;
    int edits_{0}; // edits seen so far: a parse started before the latest one is out of date
    bool recolouring_{false};
};

// Whether a comment, from its start, is a speaker note: `// NOTE: ...`.
[[nodiscard]] bool isSpeakerNote(QStringView comment);

// Makes a Qt Quick text item draw its document anew, colours included; for the item that owns
// a QQuickTextDocument (its parent).
void redrawText(QQuickTextDocument *document);

// Typst colours for any text item's document in QML (the source lens):
// TypstColours { document: edit.textDocument }.
class TypstColours : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickTextDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    // The file whose language colours it (Typst's for none).
    Q_PROPERTY(QString path READ path WRITE setPath NOTIFY pathChanged)

  public:
    using QObject::QObject;
    [[nodiscard]] QQuickTextDocument *document() const { return document_; }
    void setDocument(QQuickTextDocument *document);
    [[nodiscard]] QString path() const { return path_; }
    void setPath(const QString &path);

  signals:
    void documentChanged();
    void pathChanged();

  private:
    void applyLanguage();
    QPointer<QQuickTextDocument> document_;
    QPointer<TypstHighlighter> highlighter_;
    QString path_;
};

} // namespace typstuff::ui
