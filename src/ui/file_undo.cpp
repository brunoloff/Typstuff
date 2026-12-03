#include "ui/file_undo.hpp"

#include <QTextCursor>
#include <QTextDocument>

#include <algorithm>

namespace typstuff::ui {

QString plainText(const QTextDocument *text) {
    QString plain = text->toRawText();
    plain.replace(QChar::ParagraphSeparator, QLatin1Char('\n'));
    plain.replace(QChar::LineSeparator, QLatin1Char('\n'));
    return plain;
}

void FileUndo::keep(const QString &path, QTextDocument *text) {
    files_.erase(path);
    if (path.isEmpty() || text == nullptr || !text->isUndoAvailable())
        return;
    std::vector<QString> states{plainText(text)}; // newest first
    while (text->isUndoAvailable() && states.size() <= maxSteps) {
        text->undo();
        states.push_back(plainText(text));
    }
    History history{states.back(), {}, states.front()};
    for (auto it = states.rbegin(); it + 1 != states.rend(); ++it)
        if (*it != *(it + 1))
            history.steps.push_back(doc::textDifference(path, *it, *(it + 1)));
    files_[path] = std::move(history);
}

void FileUndo::record(const QString &path, const QString &before, const QString &after) {
    if (before == after)
        return;
    auto found = files_.find(path);
    if (found == files_.end() || found->second.latest != before)
        found = files_.insert_or_assign(path, History{before, {}, before}).first;
    History &history = found->second;
    history.steps.push_back(doc::textDifference(path, before, after));
    history.latest = after;
    if (history.steps.size() > maxSteps) { // the oldest step becomes part of the oldest text
        const doc::FileChange &oldest = history.steps.front();
        history.oldest.replace(oldest.position, oldest.removed, oldest.inserted);
        history.steps.erase(history.steps.begin());
    }
}

bool FileUndo::load(const QString &path, QTextDocument *text, const QString &current) {
    const auto found = files_.find(path);
    const bool replay = found != files_.end() && found->second.latest == current;
    text->setPlainText(replay ? found->second.oldest : current);
    text->clearUndoRedoStacks();
    if (replay) {
        for (const doc::FileChange &step : found->second.steps) {
            text->setModified(false); // each its own step: Qt merges edits while modified
            QTextCursor cursor(text);
            cursor.setPosition(static_cast<int>(step.position));
            cursor.setPosition(static_cast<int>(step.position + step.removed),
                               QTextCursor::KeepAnchor);
            cursor.insertText(step.inserted);
        }
        text->setModified(false);
    }
    if (found != files_.end())
        files_.erase(found);
    if (replay && plainText(text) != current) { // a step that did not apply as read: no steps
        text->setPlainText(current);
        text->clearUndoRedoStacks();
        return false;
    }
    return replay;
}

} // namespace typstuff::ui
