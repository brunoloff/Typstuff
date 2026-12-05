#include "ui/ai_server.hpp"

#include <QJsonDocument>
#include <QLocalSocket>
#include <QPointer>

namespace typstuff::ui {

namespace {

QJsonObject result(const QJsonValue &id, const QJsonObject &value) {
    return {{QStringLiteral("jsonrpc"), QStringLiteral("2.0")}, {QStringLiteral("id"), id},
            {QStringLiteral("result"), value}};
}

QJsonObject failure(const QJsonValue &id, int code, const QString &message) {
    return {{QStringLiteral("jsonrpc"), QStringLiteral("2.0")},
            {QStringLiteral("id"), id},
            {QStringLiteral("error"),
             QJsonObject{{QStringLiteral("code"), code}, {QStringLiteral("message"), message}}}};
}

QJsonObject toolResult(const QJsonValue &id, const AiServer::Outcome &outcome) {
    return result(id, {{QStringLiteral("content"),
                        QJsonArray{QJsonObject{{QStringLiteral("type"), QStringLiteral("text")},
                                               {QStringLiteral("text"), outcome.text}}}},
                       {QStringLiteral("isError"), outcome.error}});
}

void send(QLocalSocket *socket, const QJsonObject &reply) {
    socket->write(QJsonDocument(reply).toJson(QJsonDocument::Compact) + '\n');
}

} // namespace

AiServer::AiServer(QJsonArray tools, Handler handler, QObject *parent)
    : QObject(parent), tools_(std::move(tools)), handler_(std::move(handler)) {
    connect(&server_, &QLocalServer::newConnection, this, &AiServer::accepted);
}

bool AiServer::listen(const QString &name) {
    server_.close();
    QLocalServer::removeServer(name); // a stale socket left by a typstuff that did not quit
    server_.setSocketOptions(QLocalServer::UserAccessOption);
    if (!server_.listen(name)) {
        qWarning("typstuff's AI server could not listen as %s: %s", qPrintable(name),
                 qPrintable(server_.errorString()));
        return false;
    }
    return true;
}

void AiServer::close() { server_.close(); }

void AiServer::answerLater(const QString &tool, Later handler) {
    later_.insert(tool, std::move(handler));
}

void AiServer::accepted() {
    while (QLocalSocket *socket = server_.nextPendingConnection()) {
        connect(socket, &QLocalSocket::disconnected, socket, &QObject::deleteLater);
        connect(socket, &QLocalSocket::readyRead, this, [this, socket] {
            while (socket->canReadLine()) {
                const QJsonDocument message = QJsonDocument::fromJson(socket->readLine().trimmed());
                if (message.isObject())
                    received(socket, message.object());
                else
                    send(socket, failure(QJsonValue::Null, -32700, QStringLiteral("not JSON")));
            }
        });
    }
}

// A message answered now, or (a call of a tool that answers later) once that tool has.
void AiServer::received(QLocalSocket *socket, const QJsonObject &message) {
    const QJsonObject params = message.value(QStringLiteral("params")).toObject();
    const auto later = later_.constFind(params.value(QStringLiteral("name")).toString());
    if (message.value(QStringLiteral("method")).toString() == QStringLiteral("tools/call") &&
        message.contains(QStringLiteral("id")) && later != later_.constEnd()) {
        const QJsonValue id = message.value(QStringLiteral("id"));
        (*later)(params.value(QStringLiteral("arguments")).toObject(),
                 [socket = QPointer<QLocalSocket>(socket), id](const Outcome &outcome) {
                     if (socket)
                         send(socket, toolResult(id, outcome));
                 });
        return;
    }
    const QJsonObject reply = answer(message);
    if (!reply.isEmpty())
        send(socket, reply);
}

QJsonObject AiServer::answer(const QJsonObject &message) const {
    const QString method = message.value(QStringLiteral("method")).toString();
    if (!message.contains(QStringLiteral("id")))
        return {}; // a notification (notifications/initialized, …)
    const QJsonValue id = message.value(QStringLiteral("id"));
    const QJsonObject params = message.value(QStringLiteral("params")).toObject();
    if (method == QStringLiteral("initialize")) {
        const QString version = params.value(QStringLiteral("protocolVersion")).toString(QStringLiteral("2025-06-18"));
        return result(
            id, {{QStringLiteral("protocolVersion"), version},
                 {QStringLiteral("capabilities"),
                  QJsonObject{{QStringLiteral("tools"), QJsonObject{}}}},
                 {QStringLiteral("serverInfo"),
                  QJsonObject{{QStringLiteral("name"), QStringLiteral("typstuff")},
                              {QStringLiteral("version"), QStringLiteral("1")}}},
                 {QStringLiteral("instructions"),
                  QStringLiteral(
                      "typstuff, a Typst and LaTeX editor: list_requests shows the AI requests "
                      "written in the document; answer them with reply.")}});
    }
    if (method == QStringLiteral("ping"))
        return result(id, {});
    if (method == QStringLiteral("tools/list"))
        return result(id, {{QStringLiteral("tools"), tools_}});
    if (method == QStringLiteral("tools/call")) {
        return toolResult(id, handler_(params.value(QStringLiteral("name")).toString(),
                                       params.value(QStringLiteral("arguments")).toObject()));
    }
    return failure(id, -32601, QStringLiteral("unknown method: ") + method);
}

} // namespace typstuff::ui
