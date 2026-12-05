#pragma once

#include <QHash>
#include <QJsonArray>
#include <QJsonObject>
#include <QLocalServer>
#include <QObject>

#include <functional>

class QLocalSocket;

namespace typstuff::ui {

// The AI assistant's MCP server (docs/ai.md): JSON-RPC messages, one per line, on a local
// socket that `typstuff --mcp <name>` relays an agent's stdio to. It answers `initialize`,
// `tools/list` and `tools/call` (the tools are given, and called through a handler; a tool
// can answer later instead, as one that waits for the user does).
class AiServer : public QObject {
    Q_OBJECT

  public:
    // A tool's result text, or an error (isError) for the agent to see.
    struct Outcome {
        QString text;
        bool error{false};
    };
    using Handler = std::function<Outcome(const QString &tool, const QJsonObject &arguments)>;
    // A tool answering later: it is given what to call with its outcome (nothing happens if
    // the agent has gone by then).
    using Reply = std::function<void(const Outcome &)>;
    using Later = std::function<void(const QJsonObject &arguments, Reply reply)>;

    AiServer(QJsonArray tools, Handler handler, QObject *parent = nullptr);
    // Listens under name (any server listening there before is replaced); false on failure.
    bool listen(const QString &name);
    void close();
    // A tool (listed among the tools given) that answers later.
    void answerLater(const QString &tool, Later handler);
    [[nodiscard]] QString name() const { return server_.serverName(); }

    // The answer to one JSON-RPC message, or an empty object for a notification.
    [[nodiscard]] QJsonObject answer(const QJsonObject &message) const;

  private:
    void accepted();
    void received(QLocalSocket *socket, const QJsonObject &message);
    QLocalServer server_;
    QJsonArray tools_;
    Handler handler_;
    QHash<QString, Later> later_;
};

} // namespace typstuff::ui
