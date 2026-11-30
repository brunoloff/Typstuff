// The AI assistant's MCP tools (docs/ai.md, "The connection"): what the agent can read, and
// how it answers.
#include "ui/ai_assistant.hpp"

#include <QJsonDocument>

namespace peertype::ui {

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
             "The AI requests sent to you in the PeerType project, each with its id, kind "
             "(fill: write text to replace it; question: answer it), file, line, its thread "
             "(the request, then any earlier proposal and how to change it, or the questions "
             "and answers so far) and the text before and after it.",
             {}, {}),
        tool("read_file", "A project file's text as it is now in the editor.",
             {{QStringLiteral("path"), stringProperty("The file's path in the project, as main.typ or chapters/one.typ.")}},
             {QStringLiteral("path")}),
        tool("project_info", "The project's files, its main file and the compile's errors.", {}, {}),
        tool("propose",
             "A proposal for a fill-in request: Typst markup that replaces the request once the "
             "user accepts it.",
             {{QStringLiteral("id"), stringProperty("The request's id.")},
              {QStringLiteral("text"), stringProperty("The Typst markup to put in place of the request.")}},
             idAndText),
        tool("reply", "An answer to a question request, added to its thread.",
             {{QStringLiteral("id"), stringProperty("The request's id.")},
              {QStringLiteral("text"), stringProperty("The answer (Typst markup).")}},
             idAndText),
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

AiServer::Outcome AiAssistant::answer(const QString &id, const QString &text, AiCall::Kind kind) {
    const std::optional<Found> found = find(id);
    if (!found)
        return {QStringLiteral("No request has the id %1 (it may have been removed).").arg(id), true};
    if (found->call.kind != kind)
        return {kind == AiCall::Kind::Fill ? QStringLiteral("That request is a question: use reply.")
                                           : QStringLiteral("That request is a fill-in: use propose."),
                true};
    QStringList parts = found->call.parts;
    if (kind == AiCall::Kind::Fill)
        parts = {parts.front(), text};
    else
        parts << text;
    const QString call = text::aiCallText(kind, parts);
    const std::vector<AiCall> check = text::aiCalls(call);
    if (check.size() != 1 || check.front().parts != parts)
        return {QStringLiteral("The text's brackets do not balance: escape a lone [ or ] as \\[ or \\]."), true};
    if (!rewrite(*found, call))
        return {QStringLiteral("The document did not take the change."), true};
    sent_.remove(id);
    refresh();
    record(kind == AiCall::Kind::Fill ? QStringLiteral("proposed") : QStringLiteral("answered"), *found, text);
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
    if (name == QStringLiteral("propose"))
        return answer(id, text, AiCall::Kind::Fill);
    if (name == QStringLiteral("reply"))
        return answer(id, text, AiCall::Kind::Question);
    return {QStringLiteral("Unknown tool: ") + name, true};
}

} // namespace peertype::ui
