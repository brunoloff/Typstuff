#include "ui/ai_assistant.hpp"

#include "language/language.hpp"

#include <QCoreApplication>
#include <QCryptographicHash>

namespace typstuff::ui {

using text::AiCall;

namespace {

// What the tool is asked to do: the requests are behind typstuff's MCP tools.
const char *const kPrompt =
    "typstuff (a Typst and LaTeX editor) has AI requests for you in this project. Use the MCP "
    "server \"typstuff\": call list_requests to see them with the text around them (read_file and "
    "project_info give more), then answer every one with reply(id, text): markup of the "
    "request's file (Typst in a .typ file, LaTeX in a .tex file), in the "
    "document's language, added to the request's thread (its parts alternate: the user's "
    "questions, your answers). A request of kind question is a note in the text, answered in a "
    "few sentences; one of kind conversation is typeset on the page itself, so answer it as "
    "text that reads well there. When a question asks for a change to the text, call "
    "propose_edit(path, old_text, new_text, request: its id) for each change, then reply saying "
    "what you propose. A request "
    "of kind chat is a message the user typed in typstuff's AI panel, with the file, line and "
    "selected text they were at: answer it with chat_reply(text), and when it asks for a change "
    "to the text, call propose_edit(path, old_text, new_text) for each change. In propose_edit, "
    "old_text is the file's text exactly as read_file gives it and occurs only once in the file "
    "(take enough of the text around it), outside any AI request; the user accepts or rejects "
    "each edit. Do not change any "
    "file yourself: your answers go through those tools. You may read other files (outside the "
    "project too) and run commands: typstuff asks the user when they need permission.";

QString kindName(AiCall::Kind kind) {
    return kind == AiCall::Kind::Conversation ? QStringLiteral("conversation")
                                              : QStringLiteral("question");
}

} // namespace

AiAssistant::AiAssistant(project::Project &project, AppSettings &settings, QObject *parent)
    : QObject(parent), project_(project), settings_(settings),
      server_(tools(), [this](const QString &tool, const QJsonObject &args) { return callTool(tool, args); },
              this) {
    refreshTimer_.setSingleShot(true);
    refreshTimer_.setInterval(300);
    connect(&refreshTimer_, &QTimer::timeout, this, &AiAssistant::refresh);
    connect(&project_, &project::Project::opened, this, &AiAssistant::opened);
    connect(&project_, &project::Project::editedLocally, &refreshTimer_, qOverload<>(&QTimer::start));
    connect(&project_, &project::Project::fileChanged, &refreshTimer_, qOverload<>(&QTimer::start));
    connect(&project_, &project::Project::filesChanged, &refreshTimer_, qOverload<>(&QTimer::start));
    connect(&runner_, &AiRunner::finished, this, &AiAssistant::ran);
    server_.answerLater(QStringLiteral("approve"),
                        [this](const QJsonObject &arguments, AiServer::Reply reply) {
                            asked(arguments, std::move(reply));
                        });
}

void AiAssistant::setDiagnostics(std::function<QJsonArray()> diagnostics) {
    diagnostics_ = std::move(diagnostics);
}

void AiAssistant::opened() {
    runner_.stop();
    forgetAsked();
    sent_.clear();
    messages_.clear();
    lastError_.clear();
    history_.setFolder(project_.folder());
    restoreEdits();
    const QByteArray hash = QCryptographicHash::hash(project_.folder().toUtf8(), QCryptographicHash::Sha1);
    server_.listen(QStringLiteral("typstuff-ai-") + QString::fromLatin1(hash.toHex().left(12)));
    refresh();
    emit stateChanged();
    emit historyChanged();
    emit editsChanged();
}

QString AiAssistant::idOf(const QString &path, const AiCall &call) {
    const QString key = path + QChar(0x1f) + (call.parts.isEmpty() ? QString() : call.parts.front());
    return QString::fromLatin1(
        QCryptographicHash::hash(key.toUtf8(), QCryptographicHash::Sha1).toHex().left(10));
}

std::optional<AiAssistant::Found> AiAssistant::find(const QString &id) const {
    for (const auto &[path, text] : project_.doc().texts())
        for (const AiCall &call : language::languageFor(path).aiCalls(text))
            if (idOf(path, call) == id)
                return Found{path, call};
    return std::nullopt;
}

void AiAssistant::refresh() {
    QVariantList found;
    for (const auto &[path, text] : project_.doc().texts()) {
        for (const AiCall &call : language::languageFor(path).aiCalls(text)) {
            const QString id = idOf(path, call);
            const QString status = sent_.contains(id)           ? QStringLiteral("working")
                                   : call.parts.size() % 2 == 0 ? QStringLiteral("answered")
                                                                : QStringLiteral("new");
            QVariantList parts;
            for (const QString &part : call.parts)
                parts << part;
            found.append(QVariantMap{
                {QStringLiteral("id"), id},
                {QStringLiteral("kind"), kindName(call.kind)},
                {QStringLiteral("path"), path},
                {QStringLiteral("line"), static_cast<int>(text.left(call.start).count(QLatin1Char('\n'))) + 1},
                {QStringLiteral("start"), static_cast<int>(call.start)},
                {QStringLiteral("end"), static_cast<int>(call.end)},
                {QStringLiteral("parts"), parts},
                {QStringLiteral("status"), status}});
        }
    }
    if (found == requests_)
        return;
    requests_ = found;
    emit requestsChanged();
}

QVariantMap AiAssistant::requestAt(const QString &path, int position) const {
    for (const QVariant &entry : requests_) {
        const QVariantMap r = entry.toMap();
        if (r.value(QStringLiteral("path")).toString() == path &&
            r.value(QStringLiteral("start")).toInt() <= position && position <= r.value(QStringLiteral("end")).toInt())
            return r;
    }
    return {};
}

// A request's call rewritten: this device's edit, which the editors showing the file take in.
bool AiAssistant::rewrite(const Found &found, const QString &text) {
    std::optional<QString> now = project_.doc().text(found.path);
    if (!now)
        return false;
    now->replace(found.call.start, found.call.end - found.call.start, text);
    const bool done = project_.replaceText(found.path, *now);
    refresh();
    return done;
}

void AiAssistant::record(const QString &event, const Found &found, const QString &text) {
    QJsonObject entry{{QStringLiteral("event"), event},
                      {QStringLiteral("kind"), kindName(found.call.kind)},
                      {QStringLiteral("path"), found.path},
                      {QStringLiteral("request"), found.call.parts.value(0)}};
    if (!text.isEmpty())
        entry.insert(QStringLiteral("text"), text);
    note(entry);
}

// An event in the history, with the tool that answers.
void AiAssistant::note(QJsonObject entry) {
    entry.insert(QStringLiteral("tool"), settings_.aiTool());
    history_.add(entry);
    emit historyChanged();
}

void AiAssistant::send(const QString &id) {
    const std::optional<Found> found = find(id);
    if (!found)
        return;
    sent_.insert(id);
    record(QStringLiteral("sent"), *found, found->call.parts.size() > 1 ? found->call.parts.back() : QString());
    refresh();
    startRun();
}

void AiAssistant::sendAll() {
    const QVariantList requests = requests_; // send() refreshes requests_
    for (const QVariant &entry : requests) {
        const QVariantMap r = entry.toMap();
        if (r.value(QStringLiteral("status")).toString() == QStringLiteral("new"))
            send(r.value(QStringLiteral("id")).toString());
    }
}

void AiAssistant::remove(const QString &id) {
    const std::optional<Found> found = find(id);
    if (!found)
        return;
    sent_.remove(id);
    record(QStringLiteral("removed"), *found);
    rewrite(*found, {});
}

void AiAssistant::refine(const QString &id, const QString &text) {
    const std::optional<Found> found = find(id);
    if (!found || text.trimmed().isEmpty())
        return;
    const language::Language &language = language::languageFor(found->path);
    QStringList parts = found->call.parts;
    parts << language.aiPartText(text.trimmed());
    rewrite(*found, language.aiCallText(found->call.kind, parts));
    send(id); // the id is the first part's: unchanged
}

QString AiAssistant::setPrompt(const QString &id, const QString &text) {
    const std::optional<Found> found = find(id);
    if (!found)
        return {};
    const language::Language &language = language::languageFor(found->path);
    AiCall call = found->call;
    call.parts.front() = language.aiPartText(text.trimmed());
    if (call.parts == found->call.parts)
        return id;
    if (!rewrite(*found, language.aiCallText(call.kind, call.parts)))
        return {};
    return idOf(found->path, call);
}

void AiAssistant::setHistoryShared(bool shared) {
    if (shared == history_.shared())
        return;
    history_.setShared(shared);
    emit historyChanged();
}

std::optional<std::pair<QString, QString>> AiAssistant::sharedHistory() const {
    if (!history_.shared())
        return std::nullopt;
    const QString text = history_.text();
    if (text.isEmpty())
        return std::nullopt;
    return std::make_pair(AiHistory::relativePath(), text);
}

// A run for what was sent, or another after the one going.
void AiAssistant::startRun() {
    if (runner_.busy())
        again_ = true;
    else
        run();
}

void AiAssistant::run() {
    again_ = false;
    // The relay is this program (in an AppImage, the AppImage), unless named.
    const QString program = qEnvironmentVariableIsSet("TYPSTUFF_MCP_RELAY") ? qEnvironmentVariable("TYPSTUFF_MCP_RELAY")
                            : qEnvironmentVariableIsSet("APPIMAGE")        ? qEnvironmentVariable("APPIMAGE")
                                                                           : QCoreApplication::applicationFilePath();
    const QString config = history_.writeMcpConfig(program, server_.name());
    const QStringList command = AiRunner::commandFor(
        settings_.aiTool(), settings_.aiCommand(), QString::fromUtf8(kPrompt), config,
        settings_.aiTool() == QStringLiteral("custom") ? QString() : history_.session(),
        settings_.aiModel());
    QString error;
    if (!runner_.start(project_.folder(), command, error)) {
        lastError_ = error;
        sent_.clear();
        messages_.clear();
        refresh();
    } else {
        lastError_.clear();
    }
    emit stateChanged();
}

void AiAssistant::ran(const QString &error, const QString &session) {
    history_.setSession(session);
    forgetAsked();
    if (!error.isEmpty())
        lastError_ = error;
    else if ((!sent_.isEmpty() || !messages_.isEmpty()) && !again_)
        lastError_ = QStringLiteral("The assistant finished without answering every request.");
    if (again_) {
        run();
        return;
    }
    sent_.clear();
    messages_.clear();
    refresh();
    emit stateChanged();
}

} // namespace typstuff::ui
