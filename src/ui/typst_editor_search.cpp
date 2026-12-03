// TypstEditor: the find bar's matches, and replacing matches in this file and in others.
#include "ui/typst_editor.hpp"

#include "text/search.hpp"
#include "ui/workspace.hpp"

#include <QTextCursor>
#include <QTextDocument>

namespace typstuff::ui {
namespace {

// The edits (last first) made in the editor's document as one step to undo; typed() sends
// them to the project.
void replaceInDocument(QTextDocument *document, const std::vector<text::TextEdit> &edits) {
    if (edits.empty())
        return;
    QTextCursor cursor(document);
    // Undoing an edit block puts the editor's cursor where this cursor was when the block began:
    // at the first change, not at the start of the text.
    cursor.setPosition(static_cast<int>(edits.back().start));
    document->setModified(false); // a step of its own (see applyCompletion)
    cursor.beginEditBlock();
    for (const text::TextEdit &edit : edits) {
        cursor.setPosition(static_cast<int>(edit.start));
        cursor.setPosition(static_cast<int>(edit.end), QTextCursor::KeepAnchor);
        cursor.insertText(edit.text);
    }
    cursor.endEditBlock();
    document->setModified(false);
}

// The edits (last first) made to a file not shown, kept as a step to undo when it is shown.
// Returns how many the project took (none more once one is refused: the file is gone).
int replaceInFile(project::Project &project, FileUndo &undo, const QString &path,
                  const QString &before, const std::vector<text::TextEdit> &edits) {
    QString after = before;
    int made = 0;
    for (const text::TextEdit &edit : edits) {
        if (!project.edit(path, edit.start, edit.end - edit.start, edit.text)) {
            qWarning("typstuff: %s could not be changed; %d replacements made in it",
                     qUtf8Printable(path), made);
            break;
        }
        after.replace(edit.start, edit.end - edit.start, edit.text);
        ++made;
    }
    undo.record(path, before, after);
    return made;
}

} // namespace

QVariantList TypstEditor::find(const QString &query, const QVariantMap &options) const {
    QVariantList found;
    if (textDocument() == nullptr)
        return found;
    for (const qsizetype at : text::matchesIn(editorText(), query, searchOptions(options), 1000))
        found.append(QVariantMap{{QStringLiteral("start"), static_cast<int>(at)},
                                 {QStringLiteral("end"), static_cast<int>(at + query.size())}});
    return found;
}

int TypstEditor::replaceMatches(const QVariantList &matches, const QString &query,
                                const QString &replacement, const QVariantMap &options) {
    Workspace *workspace = Workspace::create(nullptr, nullptr);
    if (workspace == nullptr || textDocument() == nullptr)
        return 0;
    project::Project &project = workspace->project();
    std::map<QString, std::vector<qsizetype>> byFile;
    for (const QVariant &match : matches) {
        const QVariantMap m = match.toMap();
        byFile[m.value(QStringLiteral("path")).toString()].push_back(
            m.value(QStringLiteral("position")).toLongLong());
    }
    int replaced = 0;
    for (auto &[path, positions] : byFile) {
        const bool here = path == path_;
        const QString before = here ? editorText() : project.doc().text(path).value_or(QString());
        const std::vector<text::TextEdit> edits = text::replacementEdits(
            before, std::move(positions), query, replacement, searchOptions(options));
        if (here) {
            replaceInDocument(textDocument(), edits);
            replaced += static_cast<int>(edits.size());
        } else {
            replaced += replaceInFile(project, undo_, path, before, edits);
        }
    }
    return replaced;
}

} // namespace typstuff::ui
