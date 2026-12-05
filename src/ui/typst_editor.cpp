#include "ui/typst_editor.hpp"

#include "latex/latex_editing.hpp"
#include "project/async.hpp"
#include "project/authorship.hpp"
#include "text/conflicts.hpp"
#include "typst/formatting.hpp"
#include "typst/inspect.hpp"
#include "ui/language_map.hpp"
#include "ui/typst_highlighter.hpp"
#include "ui/workspace.hpp"

#include <QQuickItem>
#include <QTextBlock>
#include <QTextCursor>
#include <QTextDocument>

#include <algorithm>

namespace typstuff::ui {
namespace {

project::Project *currentProject() {
    Workspace *workspace = Workspace::create(nullptr, nullptr);
    return workspace == nullptr ? nullptr : &workspace->project();
}

// The toolbar's view of the styles at a place.
QVariantMap stylesMap(const typst::Styles &s) {
    static const QStringList modes{QStringLiteral("markup"), QStringLiteral("math"),
                                   QStringLiteral("code"), QStringLiteral("raw")};
    return {{QStringLiteral("mode"), modes.value(static_cast<int>(s.mode))},
            {QStringLiteral("bold"), s.bold},
            {QStringLiteral("italic"), s.italic},
            {QStringLiteral("underline"), s.underline},
            {QStringLiteral("strike"), s.strike},
            {QStringLiteral("highlight"), s.highlight},
            {QStringLiteral("code"), s.code},
            {QStringLiteral("superscript"), s.superscript},
            {QStringLiteral("subscript"), s.subscript},
            {QStringLiteral("math"), s.math},
            {QStringLiteral("displayMath"), s.displayMath},
            {QStringLiteral("link"), s.link},
            {QStringLiteral("footnote"), s.footnote},
            {QStringLiteral("quote"), s.quote},
            {QStringLiteral("heading"), s.heading},
            {QStringLiteral("list"), s.list}};
}

// The styles at a place of a LaTeX text: only its mode (math, verbatim text or a comment as
// raw, else markup); the format bar's styles are Typst's.
typst::Styles latexStyles(const QString &text, qsizetype position) {
    typst::Styles styles;
    switch (latex::contextAt(text, position).mode) {
    case latex::Context::Mode::Math:
        styles.mode = typst::TextMode::Math;
        styles.math = true;
        break;
    case latex::Context::Mode::Verbatim:
    case latex::Context::Mode::Comment:
        styles.mode = typst::TextMode::Raw;
        break;
    case latex::Context::Mode::Prose:
        break;
    }
    return styles;
}

} // namespace

TypstEditor::TypstEditor(QObject *parent) : QObject(parent) {
    marks_.setSingleShot(true);
    marks_.setInterval(150);
    connect(&marks_, &QTimer::timeout, this, &TypstEditor::refreshMarks);
    if (project::Project *project = currentProject()) {
        connect(project, &project::Project::fileChanged, this, &TypstEditor::remoteChange);
        // Another project's file of the same name keeps the path: its text is read all the
        // same, or the next edit is diffed against the last project's text.
        connect(project, &project::Project::opened, this, [this] {
            undo_.clear();
            load();
        });
        connect(project, &project::Project::authorshipChanged, &marks_,
                qOverload<>(&QTimer::start));
    }
}

TypstEditor::~TypstEditor() = default;

QTextDocument *TypstEditor::textDocument() const {
    return document_ ? document_->textDocument() : nullptr;
}

void TypstEditor::setDocument(QQuickTextDocument *document) {
    if (document_ == document)
        return;
    disconnect(contents_);
    delete highlighter_;
    highlighter_ = nullptr;
    document_ = document;
    if (QTextDocument *text = textDocument()) {
        highlighter_ = new TypstHighlighter(text);
        highlighter_->setLanguage(language::languageFor(path_));
        connect(highlighter_, &TypstHighlighter::recoloured, this, &TypstEditor::redraw);
        contents_ = connect(text, &QTextDocument::contentsChanged, this, &TypstEditor::typed);
    }
    load();
    emit documentChanged();
}

void TypstEditor::setPath(const QString &path) {
    if (path_ == path)
        return;
    emit pathChanging();
    applying_ = true; // reading the steps back undoes them: nothing to send
    undo_.keep(path_, textDocument());
    applying_ = false;
    path_ = path;
    if (highlighter_ != nullptr)
        highlighter_->setLanguage(language::languageFor(path_));
    load();
    emit pathChanged();
}

QVariantMap TypstEditor::language() const { return languageMap(language::languageFor(path_)); }

QString TypstEditor::editorText() const { return plainText(textDocument()); }

void TypstEditor::load() {
    project::Project *project = currentProject();
    QTextDocument *text = textDocument();
    if (project == nullptr || text == nullptr)
        return;
    const std::optional<QString> projectText = project->doc().text(path_);
    shadow_ = projectText.value_or(QString());
    if (hasText_ != projectText.has_value()) {
        hasText_ = projectText.has_value();
        emit hasTextChanged();
    }
    applying_ = true;
    undo_.load(path_, text, shadow_); // with its undo steps from before, if it is as it was
    observeViewport();
    loaded_ = true;               // for the colours' redraw, which comes after
    redrawAll();                  // in case its colours are the last file's: no recolouring then
    revision_ = text->revision(); // the loaded text is the project's already
    applying_ = false;
    refreshMarks();
}

// The text drawn again with its colours. After a file is loaded, all of what Qt's text item drew
// is dropped (once: it lays the whole text out again): it redraws a changed text from the first
// piece it drew before, which after a long file seen from its middle is that far into the text,
// and the new file's lines before it stayed blank (their numbers shown). The colours come a
// moment after the text, and their ordinary redraw would replace this one, so it is asked then.
void TypstEditor::redraw() {
    if (!loaded_) {
        redrawText(document_);
        return;
    }
    loaded_ = false;
    redrawAll();
}

void TypstEditor::redrawAll() {
    QObject *item = document_ ? document_->parent() : nullptr;
    if (item != nullptr && !QMetaObject::invokeMethod(item, "q_invalidate")) // as images arrive
        qWarning("typstuff: the text item could not be asked to draw the new file whole");
}

// A long text is drawn only where it shows, as Qt's text item does for text set through its
// `text` property but not for text loaded into its document (as here): otherwise every
// keystroke draws all of it again.
void TypstEditor::observeViewport() {
    constexpr qsizetype long_text = 10000; // Qt's own threshold
    if (auto *item = qobject_cast<QQuickItem *>(document_->parent()))
        item->setFlag(QQuickItem::ItemObservesViewport, shadow_.size() > long_text);
}

// What the user typed: compared with the last known text, so that formatting-only changes
// (the highlighter's) send nothing. Those do not change the document's revision, so they are
// passed over before copying the text, which in a long file is what would take the time.
void TypstEditor::typed() {
    project::Project *project = currentProject();
    if (applying_ || project == nullptr || textDocument() == nullptr || path_.isEmpty())
        return;
    if (textDocument()->revision() == revision_)
        return;
    revision_ = textDocument()->revision();
    const QString now = editorText();
    if (now == shadow_)
        return;
    const doc::FileChange change = doc::textDifference(path_, shadow_, now);
    if (project->edit(path_, change.position, change.removed, change.inserted)) {
        shadow_ = now;
        marks_.start();
    } else
        load(); // the project refused it (the file is gone): show what it has
}

void TypstEditor::remoteChange(const QString &path, const doc::FileChange &change) {
    QTextDocument *text = textDocument();
    if (path != path_ || text == nullptr)
        return;
    if (change.kind != doc::FileChange::Kind::Edited) {
        load();
        return;
    }
    applying_ = true;
    // A cursor edit keeps the editor's own cursor where it was relative to the text.
    QTextCursor cursor(text);
    cursor.setPosition(static_cast<int>(change.position));
    cursor.setPosition(static_cast<int>(change.position + change.removed), QTextCursor::KeepAnchor);
    cursor.insertText(change.inserted);
    applying_ = false;
    shadow_ = editorText();
    marks_.start();
}

int TypstEditor::applyCompletion(int from, int to, const QString &snippet) {
    QTextDocument *text = textDocument();
    if (text == nullptr || from < 0 || to < from)
        return to;
    qsizetype cursorOffset = 0;
    const QString expanded = expandSnippet(snippet, &cursorOffset);
    QTextCursor cursor(text);
    cursor.setPosition(from);
    cursor.setPosition(to, QTextCursor::KeepAnchor);
    // A step of its own to undo, apart from the typing before and after it: Qt merges an edit
    // into the one before only while the document is marked modified (a mark nothing else uses).
    text->setModified(false);
    cursor.insertText(expanded); // typed() sends it to the project
    text->setModified(false);
    return from + static_cast<int>(cursorOffset);
}

void TypstEditor::refreshMarks() {
    project::Project *project = currentProject();
    if (project == nullptr)
        return;
    const std::vector<project::Person> &people = project->authorship().people();
    QVariantList colors;
    for (const int person : project->lineAuthors(path_)) {
        const bool known = person >= 0 && static_cast<std::size_t>(person) < people.size();
        colors.append(
            known ? QVariant(project::personColor(people[static_cast<std::size_t>(person)].name,
                                                  people[static_cast<std::size_t>(person)].email))
                  : QVariant(-1));
    }
    lineColors_ = colors;
    emit lineColorsChanged();
    QVariantList conflicts;
    for (const text::Conflict &c : text::findConflicts(shadow_))
        conflicts.append(QVariantMap{{QStringLiteral("start"), static_cast<int>(c.start)},
                                     {QStringLiteral("end"), static_cast<int>(c.end)},
                                     {QStringLiteral("line"), c.line},
                                     {QStringLiteral("oursLabel"), c.oursLabel},
                                     {QStringLiteral("ours"), c.ours},
                                     {QStringLiteral("theirsLabel"), c.theirsLabel},
                                     {QStringLiteral("theirs"), c.theirs}});
    if (conflicts != conflicts_) {
        conflicts_ = conflicts;
        emit conflictsChanged();
    }
}

void TypstEditor::resolveConflict(int index, const QString &choice) {
    const std::vector<text::Conflict> found = text::findConflicts(shadow_);
    QTextDocument *text = textDocument();
    if (index < 0 || static_cast<std::size_t>(index) >= found.size() || text == nullptr)
        return;
    const text::Conflict &conflict = found[static_cast<std::size_t>(index)];
    const text::Resolution resolution = choice == QStringLiteral("theirs")
                                            ? text::Resolution::Theirs
                                        : choice == QStringLiteral("both") ? text::Resolution::Both
                                                                           : text::Resolution::Ours;
    QTextCursor cursor(text);
    cursor.setPosition(static_cast<int>(conflict.start));
    cursor.setPosition(static_cast<int>(conflict.end), QTextCursor::KeepAnchor);
    cursor.insertText(text::resolved(conflict, resolution)); // typed() sends it to the project
}

void TypstEditor::replaceRange(int from, int to, const QString &text) {
    QTextDocument *document = textDocument();
    if (document == nullptr || from < 0 || to < from || to > document->characterCount() - 1)
        return;
    QTextCursor cursor(document);
    cursor.setPosition(from);
    cursor.setPosition(to, QTextCursor::KeepAnchor);
    cursor.insertText(text); // typed() sends the difference to the project
}

// Of the editor's text as it is now (not the last one sent to the project, which can be a
// keystroke behind when the cursor moves): a line is a block of the document.
QVariantMap TypstEditor::lineColumn(int position) const {
    QTextDocument *text = textDocument();
    if (text == nullptr)
        return {{QStringLiteral("line"), 1}, {QStringLiteral("column"), 1}};
    const int at = std::clamp(position, 0, std::max(0, text->characterCount() - 1));
    const QTextBlock block = text->findBlock(at);
    return {{QStringLiteral("line"), block.blockNumber() + 1},
            {QStringLiteral("column"), at - block.position() + 1}};
}

QVariantMap TypstEditor::inspect(int position) const {
    return textDocument() == nullptr ? QVariantMap() : typst::inspectAt(editorText(), position);
}

QVariantList TypstEditor::spacers() const {
    return textDocument() == nullptr ? QVariantList() : typst::spacersOf(editorText());
}

QVariantList TypstEditor::setRules() const {
    return textDocument() == nullptr ? QVariantList() : typst::setRulesOf(editorText());
}

QVariantMap TypstEditor::linkAt(int position) const {
    return textDocument() == nullptr ? QVariantMap() : typst::linkIn(editorText(), position);
}

void TypstEditor::requestStyles(int position) {
    if (textDocument() == nullptr)
        return;
    const int request = ++stylesRequest_;
    const bool latex = language::languageFor(path_).id() == QStringLiteral("latex");
    project::runAsync(
        this,
        [text = editorText(), position, latex] {
            return latex ? latexStyles(text, position) : typst::stylesAt(text, position);
        },
        [this, request](const typst::Styles &found) {
            if (request == stylesRequest_)
                emit stylesFound(stylesMap(found));
        });
}

QVariantMap TypstEditor::format(const QString &command, int start, int end) {
    using C = typst::FormatCommand;
    static const QHash<QString, std::pair<C, int>> commands{
        {QStringLiteral("bold"), {C::Bold, 0}},
        {QStringLiteral("italic"), {C::Italic, 0}},
        {QStringLiteral("underline"), {C::Underline, 0}},
        {QStringLiteral("strike"), {C::Strike, 0}},
        {QStringLiteral("highlight"), {C::Highlight, 0}},
        {QStringLiteral("code"), {C::Code, 0}},
        {QStringLiteral("superscript"), {C::Superscript, 0}},
        {QStringLiteral("subscript"), {C::Subscript, 0}},
        {QStringLiteral("math"), {C::Math, 0}},
        {QStringLiteral("displayMath"), {C::DisplayMath, 0}},
        {QStringLiteral("link"), {C::Link, 0}},
        {QStringLiteral("footnote"), {C::Footnote, 0}},
        {QStringLiteral("paragraph"), {C::Paragraph, 0}},
        {QStringLiteral("heading1"), {C::Heading, 1}},
        {QStringLiteral("heading2"), {C::Heading, 2}},
        {QStringLiteral("heading3"), {C::Heading, 3}},
        {QStringLiteral("bullet"), {C::Bullet, 0}},
        {QStringLiteral("numbered"), {C::Numbered, 0}},
        {QStringLiteral("quote"), {C::Quote, 0}}};
    const auto found = commands.find(command);
    if (found == commands.end() || textDocument() == nullptr)
        return {};
    const auto edit = typst::formatEdit(editorText(), start, end, found->first, found->second);
    if (!edit)
        return {};
    replaceRange(static_cast<int>(edit->start), static_cast<int>(edit->end), edit->text);
    return {{QStringLiteral("start"), static_cast<int>(edit->selectionStart)},
            {QStringLiteral("end"), static_cast<int>(edit->selectionEnd)}};
}

QString expandSnippet(const QString &snippet, qsizetype *cursor) {
    QString out;
    qsizetype first = -1;
    for (qsizetype i = 0; i < snippet.size(); ++i) {
        if (snippet.mid(i, 2) == QStringLiteral("${")) {
            const qsizetype close = snippet.indexOf(QLatin1Char('}'), i + 2);
            if (close > 0) {
                if (first < 0)
                    first = out.size();
                out += snippet.mid(i + 2, close - i - 2);
                i = close;
                continue;
            }
        }
        out += snippet[i];
    }
    *cursor = first < 0 ? out.size() : first;
    return out;
}

} // namespace typstuff::ui
