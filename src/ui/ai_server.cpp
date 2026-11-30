#include "ui/ai_server.hpp"

#include <QJsonDocument>
#include <QLocalSocket>

namespace peertype::ui {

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

} // namespace

AiServer::AiServer(QJsonArray tools, Handler handler, QObject *parent)
    : QObject(parent), tools_(std::move(tools)), handler_(std::move(handler)) {
    connect(&server_, &QLocalServer::newConnection, this, &AiServer::accepted);
}

bool AiServer::listen(const QString &name) {
    server_.close();
    QLocalServer::removeServer(name); // a stale socket left by a PeerType that did not quit
    server_.setSocketOptions(QLocalServer::UserAccessOption);
    if (!server_.listen(name)) {
        qWarning("PeerType's AI server could not listen as %s: %s", qPrintable(name),
                 qPrintable(server_.errorString()));
        return false;
    }
    return true;
}

void AiServer::close() { server_.close(); }

void AiServer::accepted() {
    while (QLocalSocket *socket = server_.nextPendingConnection()) {
        connect(socket, &QLocalSocket::disconnected, socket, &QObject::deleteLater);
        connect(socket, &QLocalSocket::readyRead, this, [this, socket] {
            while (socket->canReadLine()) {
                const QJsonDocument message = QJsonDocument::fromJson(socket->readLine().trimmed());
                const QJsonObject reply = message.isObject()
                                              ? answer(message.object())
                                              : failure(QJsonValue::Null, -32700, QStringLiteral("not JSON"));
                if (!reply.isEmpty())
                    socket->write(QJsonDocument(reply).toJson(QJsonDocument::Compact) + '\n');
            }
        });
    }
}

QJsonObject AiServer::answer(const QJsonObject &message) const {
    const QString method = message.value(QStringLiteral("method")).toString();
    if (!message.contains(QStringLiteral("id")))
        return {}; // a notification (notifications/initialized, …)
    const QJsonValue id = message.value(QStringLiteral("id"));
    const QJsonObject params = message.value(QStringLiteral("params")).toObject();
    if (method == QStringLiteral("initialize")) {
        const QString version = params.value(QStringLiteral("protocolVersion")).toString(QStringLiteral("2025-06-18"));
        return result(id, {{QStringLiteral("protocolVersion"), version},
                           {QStringLiteral("capabilities"), QJsonObject{{QStringLiteral("tools"), QJsonObject{}}}},
                           {QStringLiteral("serverInfo"), QJsonObject{{QStringLiteral("name"), QStringLiteral("peertype")},
                                                                      {QStringLiteral("version"), QStringLiteral("1")}}},
                           {QStringLiteral("instructions"),
                            QStringLiteral("PeerType, a Typst editor: list_requests shows the AI requests "
                                           "written in the document; answer them with propose or reply.")}});
    }
    if (method == QStringLiteral("ping"))
        return result(id, {});
    if (method == QStringLiteral("tools/list"))
        return result(id, {{QStringLiteral("tools"), tools_}});
    if (method == QStringLiteral("tools/call")) {
        const Outcome outcome = handler_(params.value(QStringLiteral("name")).toString(),
                                         params.value(QStringLiteral("arguments")).toObject());
        return result(id, {{QStringLiteral("content"),
                            QJsonArray{QJsonObject{{QStringLiteral("type"), QStringLiteral("text")},
                                                   {QStringLiteral("text"), outcome.text}}}},
                           {QStringLiteral("isError"), outcome.error}});
    }
    return failure(id, -32601, QStringLiteral("unknown method: ") + method);
}

} // namespace peertype::ui
