#pragma once

#include <QJsonArray>
#include <QJsonObject>
#include <QLocalServer>
#include <QObject>

#include <functional>

namespace typstuff::ui {

// The AI assistant's MCP server (docs/ai.md): JSON-RPC messages, one per line, on a local
// socket that `typstuff --mcp <name>` relays an agent's stdio to. It answers `initialize`,
// `tools/list` and `tools/call` (the tools are given, and called through a handler).
class AiServer : public QObject {
    Q_OBJECT

  public:
    // A tool's result text, or an error (isError) for the agent to see.
    struct Outcome {
        QString text;
        bool error{false};
    };
    using Handler = std::function<Outcome(const QString &tool, const QJsonObject &arguments)>;

    AiServer(QJsonArray tools, Handler handler, QObject *parent = nullptr);
    // Listens under name (any server listening there before is replaced); false on failure.
    bool listen(const QString &name);
    void close();
    [[nodiscard]] QString name() const { return server_.serverName(); }

    // The answer to one JSON-RPC message, or an empty object for a notification.
    [[nodiscard]] QJsonObject answer(const QJsonObject &message) const;

  private:
    void accepted();
    QLocalServer server_;
    QJsonArray tools_;
    Handler handler_;
};

} // namespace typstuff::ui
