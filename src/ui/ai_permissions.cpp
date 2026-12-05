// The AI assistant's permissions (docs/ai.md, "Permissions"): Claude Code asks typstuff's
// `approve` tool (--permission-prompt-tool) before anything its rules do not allow, such as
// reading a file outside the project; the person allows or denies it in the app.
#include "ui/ai_permissions.hpp"

#include "ui/ai_assistant.hpp"

#include <QDir>
#include <QJsonDocument>

namespace typstuff::ui {

namespace {

// A path as the person reads it best: inside the project, relative to it; else from ~.
QString shownPath(const QString &path, const QString &folder) {
    if (path.isEmpty())
        return path;
    const QString absolute = QDir::cleanPath(QDir(folder).absoluteFilePath(path));
    const QString relative = QDir::cleanPath(QDir(folder).relativeFilePath(absolute));
    if (!relative.startsWith(QStringLiteral("../../")))
        return relative;
    const QString home = QDir::homePath();
    return absolute.startsWith(home + QLatin1Char('/'))
               ? QLatin1Char('~') + absolute.mid(home.size())
               : absolute;
}

QString where(const QJsonObject &input, const QString &folder) {
    const QString path = input.value(QStringLiteral("path")).toString();
    return path.isEmpty() ? QString() : QStringLiteral(" in ") + shownPath(path, folder);
}

} // namespace

QString aiPermissionText(const QString &tool, const QJsonObject &input, const QString &folder) {
    const auto field = [&input](const char *name) {
        return input.value(QLatin1String(name)).toString();
    };
    if (tool == QStringLiteral("Read") || tool == QStringLiteral("NotebookRead"))
        return QStringLiteral("Read ") + shownPath(field("file_path"), folder);
    if (tool == QStringLiteral("Edit") || tool == QStringLiteral("MultiEdit") ||
        tool == QStringLiteral("NotebookEdit"))
        return QStringLiteral("Change ") + shownPath(field("file_path"), folder);
    if (tool == QStringLiteral("Write"))
        return QStringLiteral("Write ") + shownPath(field("file_path"), folder);
    if (tool == QStringLiteral("Bash"))
        return QStringLiteral("Run: ") + field("command");
    if (tool == QStringLiteral("Grep"))
        return QStringLiteral("Search for “%1”").arg(field("pattern")) + where(input, folder);
    if (tool == QStringLiteral("Glob"))
        return QStringLiteral("List the files matching %1").arg(field("pattern")) +
               where(input, folder);
    if (tool == QStringLiteral("WebFetch"))
        return QStringLiteral("Open ") + field("url");
    if (tool == QStringLiteral("WebSearch"))
        return QStringLiteral("Search the web for “%1”").arg(field("query"));
    return tool + QLatin1Char(' ') +
           QString::fromUtf8(QJsonDocument(input).toJson(QJsonDocument::Compact)).left(300);
}

QVariantList AiAssistant::permissions() const {
    QVariantList out;
    for (const Asked &asked : asked_)
        out << QVariantMap{
            {QStringLiteral("id"), asked.id},
            {QStringLiteral("tool"), asked.tool},
            {QStringLiteral("text"), aiPermissionText(asked.tool, asked.input, project_.folder())}};
    return out;
}

// Claude Code asks (approve's arguments: tool_name, input, tool_use_id): waits for the person.
void AiAssistant::asked(const QJsonObject &arguments, AiServer::Reply reply) {
    Asked asked{arguments.value(QStringLiteral("tool_use_id")).toString(),
                arguments.value(QStringLiteral("tool_name")).toString(),
                arguments.value(QStringLiteral("input")).toObject(), std::move(reply)};
    if (asked.id.isEmpty())
        asked.id = QString::number(++askedCount_);
    asked_.append(std::move(asked));
    emit permissionsChanged();
    emit permissionWanted();
}

void AiAssistant::allow(const QString &id) { decide(id, true); }
void AiAssistant::deny(const QString &id) { decide(id, false); }

void AiAssistant::decide(const QString &id, bool allowed) {
    for (qsizetype i = 0; i < asked_.size(); ++i) {
        if (asked_.at(i).id != id)
            continue;
        const Asked asked = asked_.takeAt(i);
        const QJsonObject answer =
            allowed ? QJsonObject{{QStringLiteral("behavior"), QStringLiteral("allow")},
                                  {QStringLiteral("updatedInput"), asked.input}}
                    : QJsonObject{{QStringLiteral("behavior"), QStringLiteral("deny")},
                                  {QStringLiteral("message"),
                                   QStringLiteral("The user denied this in typstuff.")}};
        asked.reply({QString::fromUtf8(QJsonDocument(answer).toJson(QJsonDocument::Compact))});
        note({{QStringLiteral("event"),
               allowed ? QStringLiteral("allowed") : QStringLiteral("denied")},
              {QStringLiteral("kind"), QStringLiteral("permission")},
              {QStringLiteral("text"),
               aiPermissionText(asked.tool, asked.input, project_.folder())}});
        emit permissionsChanged();
        return;
    }
}

// The run ended or was stopped: what it asked is no longer waited for.
void AiAssistant::forgetAsked() {
    if (asked_.isEmpty())
        return;
    asked_.clear();
    emit permissionsChanged();
}

} // namespace typstuff::ui
