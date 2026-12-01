// The AI panel's conversation (docs/ai.md, "The conversation"): messages typed there, sent to
// the tool with where the person was; the agent's replies; the edits it proposes, kept until
// they are accepted (an ordinary edit) or rejected.
#include "ui/ai_assistant.hpp"

#include <QUuid>

#include <algorithm>

namespace peertype::ui {

namespace {

QString newId(const char *prefix) {
    return QLatin1String(prefix) + QUuid::createUuid().toString(QUuid::Id128).left(8);
}

int lineAt(const QString &text, int position) {
    return static_cast<int>(text.left(position).count(QLatin1Char('\n'))) + 1;
}

} // namespace

QString aiEditError(const std::optional<QString> &file, const QString &path, const QString &oldText,
                    const QString &newText) {
    if (!file)
        return QStringLiteral("%1 is not a text file of the project.").arg(path);
    if (oldText.isEmpty())
        return QStringLiteral("old_text is empty: give the text to replace.");
    if (oldText == newText)
        return QStringLiteral("new_text is the same as old_text.");
    const qsizetype count = file->count(oldText);
    if (count == 0)
        return QStringLiteral("old_text does not occur in %1: it must be the file's text exactly, "
                              "as read_file gives it.")
            .arg(path);
    if (count > 1)
        return QStringLiteral("old_text occurs %1 times in %2: take more of the text around it, so "
                              "that it occurs only once.")
            .arg(count)
            .arg(path);
    return {};
}

QVariantList AiAssistant::thread() const {
    QVariantList events = history_.recent(200);
    std::reverse(events.begin(), events.end());
    return events;
}

QVariantList AiAssistant::edits() const {
    QVariantList out;
    for (const AiEdit &edit : edits_)
        out.append(
            QVariantMap{{QStringLiteral("id"), edit.id},
                        {QStringLiteral("path"), edit.path},
                        {QStringLiteral("line"),
                         lineAt(project_.doc().text(edit.path).value_or(QString()), edit.position)},
                        {QStringLiteral("position"), edit.position},
                        {QStringLiteral("oldText"), edit.oldText},
                        {QStringLiteral("newText"), edit.newText}});
    return out;
}

void AiAssistant::ask(const QString &text, const QString &path, int position,
                      const QString &selection) {
    if (text.trimmed().isEmpty())
        return;
    // The editor's selection marks paragraphs with Unicode separators: plain lines for the agent.
    QString selected = selection;
    selected.replace(QChar::ParagraphSeparator, QLatin1Char('\n'))
        .replace(QChar::LineSeparator, QLatin1Char('\n'));
    const AiMessage message{newId("m"), text.trimmed(), path, position, selected};
    messages_.append(message);
    QJsonObject entry{{QStringLiteral("event"), QStringLiteral("sent")},
                      {QStringLiteral("kind"), QStringLiteral("chat")},
                      {QStringLiteral("request"), message.text},
                      {QStringLiteral("path"), path}};
    if (const std::optional<QString> file = project_.doc().text(path))
        entry.insert(QStringLiteral("line"), lineAt(*file, position));
    if (!selected.isEmpty())
        entry.insert(QStringLiteral("selection"), selected);
    note(entry);
    startRun();
}

QJsonArray AiAssistant::chatRequests() const {
    QJsonArray out;
    for (const AiMessage &message : messages_) {
        const QString text = project_.doc().text(message.path).value_or(QString());
        const int at = std::clamp(message.position, 0, static_cast<int>(text.size()));
        out.append(QJsonObject{
            {QStringLiteral("id"), message.id},
            {QStringLiteral("kind"), QStringLiteral("chat")},
            {QStringLiteral("text"), message.text},
            {QStringLiteral("file"), message.path},
            {QStringLiteral("line"), lineAt(text, at)},
            {QStringLiteral("selection"), message.selection},
            {QStringLiteral("before"), text.mid(std::max(0, at - 1500), std::min(at, 1500))},
            {QStringLiteral("after"), text.mid(at, 1500)}});
    }
    return out;
}

AiServer::Outcome AiAssistant::chatReply(const QString &text) {
    if (text.trimmed().isEmpty())
        return {QStringLiteral("The reply is empty."), true};
    messages_.clear();
    note({{QStringLiteral("event"), QStringLiteral("answered")},
          {QStringLiteral("kind"), QStringLiteral("chat")},
          {QStringLiteral("text"), text.trimmed()}});
    return {QStringLiteral("Done: the user sees it in the AI panel.")};
}

AiServer::Outcome AiAssistant::proposeEdit(const QJsonObject &arguments) {
    const QString path = arguments.value(QStringLiteral("path")).toString();
    const QString oldText = arguments.value(QStringLiteral("old_text")).toString();
    const QString newText = arguments.value(QStringLiteral("new_text")).toString();
    const std::optional<QString> file = project_.doc().text(path);
    if (const QString error = aiEditError(file, path, oldText, newText); !error.isEmpty())
        return {error, true};
    const AiEdit edit{newId("e"), path, oldText, newText, static_cast<int>(file->indexOf(oldText))};
    edits_.append(edit);
    messages_.clear(); // an edit answers a request for one
    note({{QStringLiteral("event"), QStringLiteral("proposed")},
          {QStringLiteral("kind"), QStringLiteral("edit")},
          {QStringLiteral("id"), edit.id},
          {QStringLiteral("path"), path},
          {QStringLiteral("line"), lineAt(*file, edit.position)},
          {QStringLiteral("old"), oldText},
          {QStringLiteral("text"), newText}});
    emit editsChanged();
    return {QStringLiteral("Proposed: the user accepts or rejects it in the AI panel.")};
}

void AiAssistant::acceptEdit(const QString &id) {
    const auto it =
        std::find_if(edits_.begin(), edits_.end(), [&id](const AiEdit &e) { return e.id == id; });
    if (it == edits_.end())
        return;
    std::optional<QString> file = project_.doc().text(it->path);
    // The file may have changed since: old_text must still be there, once.
    if (const QString error = aiEditError(file, it->path, it->oldText, it->newText);
        !error.isEmpty()) {
        lastError_ = QStringLiteral("The edit no longer applies: ") + error;
        emit stateChanged();
        return;
    }
    file->replace(file->indexOf(it->oldText), it->oldText.size(), it->newText);
    if (!project_.replaceText(it->path, *file)) {
        lastError_ = QStringLiteral("The document did not take the edit.");
        emit stateChanged();
        return;
    }
    const AiEdit edit = *it;
    edits_.erase(it);
    note({{QStringLiteral("event"), QStringLiteral("accepted")},
          {QStringLiteral("kind"), QStringLiteral("edit")},
          {QStringLiteral("id"), edit.id},
          {QStringLiteral("path"), edit.path}});
    emit editsChanged();
}

void AiAssistant::rejectEdit(const QString &id) {
    const auto it =
        std::find_if(edits_.begin(), edits_.end(), [&id](const AiEdit &e) { return e.id == id; });
    if (it == edits_.end())
        return;
    const AiEdit edit = *it;
    edits_.erase(it);
    note({{QStringLiteral("event"), QStringLiteral("rejected")},
          {QStringLiteral("kind"), QStringLiteral("edit")},
          {QStringLiteral("id"), edit.id},
          {QStringLiteral("path"), edit.path}});
    emit editsChanged();
}

} // namespace peertype::ui
