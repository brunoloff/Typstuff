// The AI assistant's MCP tools (docs/ai.md, "The connection"): what the agent can read, and
// how it answers (the chat's tools are in ai_chat.cpp).
#include "ui/ai_assistant.hpp"

#include "language/language.hpp"

#include <QJsonDocument>

namespace typstuff::ui {

using text::AiCall;

namespace {

QJsonObject tool(const char *name, const char *description, const QJsonObject &properties,
                 const QJsonArray &required) {
    return {{QStringLiteral("name"), QLatin1String(name)},
            {QStringLiteral("description"), QLatin1String(description)},
            {QStringLiteral("inputSchema"),
             QJsonObject{{QStringLiteral("type"), QStringLiteral("object")},
                         {QStringLiteral("properties"), properties},
                         {QStringLiteral("required"), required}}}};
}

QJsonObject stringProperty(const char *description) {
    return {{QStringLiteral("type"), QStringLiteral("string")},
            {QStringLiteral("description"), QLatin1String(description)}};
}

QString json(const QJsonValue &value) {
    return value.isArray() ? QString::fromUtf8(QJsonDocument(value.toArray()).toJson())
                           : QString::fromUtf8(QJsonDocument(value.toObject()).toJson());
}

} // namespace

QJsonArray AiAssistant::tools() {
    const QJsonArray idAndText{QStringLiteral("id"), QStringLiteral("text")};
    return {
        tool("list_requests",
             "The AI requests sent to you in the typstuff project, each with its id, kind "
             "(question: a note in the text; conversation: typeset on the page), file, line, its "
             "thread (the user's questions and your answers so far, alternating, the last one "
             "to answer) and the text before and after it. A chat request (kind chat) "
             "is a message from the AI panel: its text, and the file, line, selected text and "
             "the text before and after the cursor where the user was.",
             {}, {}),
        tool("read_file", "A project file's text as it is now in the editor.",
             {{QStringLiteral("path"),
               stringProperty("The file's path in the project, as main.typ or chapters/one.typ.")}},
             {QStringLiteral("path")}),
        tool("project_info", "The project's files, its main file and the compile's errors.", {},
             {}),
        tool("reply", "An answer to a request (a question or a conversation), added to its thread.",
             {{QStringLiteral("id"), stringProperty("The request's id.")},
              {QStringLiteral("text"),
               stringProperty("The answer, as markup of the request's file (Typst in a .typ file, "
                              "LaTeX in a .tex file).")}},
             idAndText),
        tool("approve",
             "typstuff's permission prompt (Claude Code's --permission-prompt-tool): asks the user "
             "whether a tool call may go ahead. Not for you to call.",
             {{QStringLiteral("tool_name"), stringProperty("The tool asking.")},
              {QStringLiteral("tool_use_id"), stringProperty("The call's id.")},
              {QStringLiteral("input"),
               QJsonObject{{QStringLiteral("type"), QStringLiteral("object")}}}},
             {QStringLiteral("tool_name"), QStringLiteral("input")}),
        tool("chat_reply",
             "A message to the user in typstuff's AI panel: the answer to a chat request.",
             {{QStringLiteral("text"), stringProperty("The message (plain text).")}},
             {QStringLiteral("text")}),
        tool("propose_edit",
             "A change to a project file, shown to the user to accept or reject; nothing changes "
             "until they accept it. old_text must occur exactly once in the file. For a change an "
             "AI request asks for, give its id as request: the edit shows with it.",
             {{QStringLiteral("path"),
               stringProperty("The file's path in the project, as main.typ.")},
              {QStringLiteral("old_text"),
               stringProperty("The text to replace, exactly as in the file, occurring once.")},
              {QStringLiteral("new_text"), stringProperty("The text to put in its place.")},
              {QStringLiteral("request"),
               stringProperty("The id of the AI request asking for it, if any.")}},
             {QStringLiteral("path"), QStringLiteral("old_text"), QStringLiteral("new_text")}),
    };
}

QJsonArray AiAssistant::openRequests() const {
    QJsonArray out;
    const doc::Texts texts = project_.doc().texts();
    for (const QVariant &entry : requests_) {
        const QVariantMap r = entry.toMap();
        const QString id = r.value(QStringLiteral("id")).toString();
        if (!sent_.contains(id))
            continue;
        const QString &text = texts.at(r.value(QStringLiteral("path")).toString());
        const int start = r.value(QStringLiteral("start")).toInt();
        const int end = r.value(QStringLiteral("end")).toInt();
        out.append(QJsonObject{
            {QStringLiteral("id"), id},
            {QStringLiteral("kind"), r.value(QStringLiteral("kind")).toString()},
            {QStringLiteral("file"), r.value(QStringLiteral("path")).toString()},
            {QStringLiteral("line"), r.value(QStringLiteral("line")).toInt()},
            {QStringLiteral("thread"), QJsonArray::fromVariantList(r.value(QStringLiteral("parts")).toList())},
            {QStringLiteral("before"), text.mid(std::max(0, start - 1500), std::min(start, 1500))},
            {QStringLiteral("after"), text.mid(end, 1500)}});
    }
    for (const QJsonValue &message : chatRequests())
        out.append(message);
    return out;
}

QJsonObject AiAssistant::projectInfo() const {
    QJsonArray files;
    for (const auto &[path, text] : project_.doc().texts())
        files.append(path);
    for (const auto &[path, bytes] : project_.binaries())
        files.append(path);
    return {{QStringLiteral("main"), project_.mainFile()},
            {QStringLiteral("files"), files},
            {QStringLiteral("errors"), diagnostics_ ? diagnostics_() : QJsonArray()}};
}

AiServer::Outcome AiAssistant::answer(const QString &id, const QString &text) {
    const std::optional<Found> found = find(id);
    if (!found)
        return {QStringLiteral("No request has the id %1 (it may have been removed).").arg(id), true};
    QStringList parts = found->call.parts;
    parts << text;
    const language::Language &language = language::languageFor(found->path);
    const QString call = language.aiCallText(found->call.kind, parts);
    const std::vector<AiCall> check = language.aiCalls(call);
    if (check.size() != 1 || check.front().parts != parts)
        return {
            language.id() == QStringLiteral("latex")
                ? QStringLiteral(
                      "The text's braces do not balance: escape a lone { or } as \\{ or \\}.")
                : QStringLiteral(
                      "The text's brackets do not balance: escape a lone [ or ] as \\[ or \\]."),
            true};
    if (!rewrite(*found, call))
        return {QStringLiteral("The document did not take the change."), true};
    sent_.remove(id);
    refresh();
    record(QStringLiteral("answered"), *found, text);
    return {QStringLiteral("Done: the user will see it in the document.")};
}

AiServer::Outcome AiAssistant::callTool(const QString &name, const QJsonObject &arguments) {
    const QString text = arguments.value(QStringLiteral("text")).toString();
    const QString id = arguments.value(QStringLiteral("id")).toString();
    if (name == QStringLiteral("list_requests"))
        return {json(openRequests())};
    if (name == QStringLiteral("project_info"))
        return {json(projectInfo())};
    if (name == QStringLiteral("read_file")) {
        const std::optional<QString> file = project_.doc().text(arguments.value(QStringLiteral("path")).toString());
        return file ? AiServer::Outcome{*file} : AiServer::Outcome{QStringLiteral("No such text file."), true};
    }
    if (name == QStringLiteral("reply"))
        return answer(id, text);
    if (name == QStringLiteral("chat_reply"))
        return chatReply(text);
    if (name == QStringLiteral("propose_edit"))
        return proposeEdit(arguments);
    return {QStringLiteral("Unknown tool: ") + name, true};
}

} // namespace typstuff::ui
