#pragma once

#include "project/project.hpp"
#include "text/ai_calls.hpp"
#include "ui/ai_history.hpp"
#include "ui/ai_runner.hpp"
#include "ui/ai_server.hpp"
#include "ui/app_settings.hpp"

#include <QJsonArray>
#include <QObject>
#include <QSet>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

#include <functional>
#include <optional>

namespace peertype::ui {

// The AI assistant (docs/ai.md): the requests written in the project's files (`#ai[…]`,
// `#ai-question[…]`), sent to an agent tool run on demand, which answers through PeerType's
// MCP server with proposals and replies that are written into the request's call; and what
// you do with them (accept, reject, remove, refine). Its history is the project's.
class AiAssistant : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("The workspace has one")
    // [{id, kind ("fill" or "question"), path, line, start, end, parts, status}], status
    // "new", "working", "proposed" (a fill-in with its proposal) or "answered" (a question
    // whose last word is an answer).
    Q_PROPERTY(QVariantList requests READ requests NOTIFY requestsChanged)
    Q_PROPERTY(bool working READ working NOTIFY stateChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY stateChanged)
    Q_PROPERTY(bool historyShared READ historyShared WRITE setHistoryShared NOTIFY historyChanged)
    Q_PROPERTY(QVariantList history READ history NOTIFY historyChanged)

  public:
    AiAssistant(project::Project &project, AppSettings &settings, QObject *parent = nullptr);
    // The compile's errors for project_info, as [{path, line, message}].
    void setDiagnostics(std::function<QJsonArray()> diagnostics);

    [[nodiscard]] QVariantList requests() const { return requests_; }
    [[nodiscard]] bool working() const { return runner_.busy(); }
    [[nodiscard]] QString lastError() const { return lastError_; }
    [[nodiscard]] bool historyShared() const { return history_.shared(); }
    void setHistoryShared(bool shared);
    [[nodiscard]] QVariantList history() const { return history_.recent(30); }
    // The history file and its text, to commit with the project when shared; none else.
    [[nodiscard]] std::optional<std::pair<QString, QString>> sharedHistory() const;

    Q_INVOKABLE void send(const QString &id);
    Q_INVOKABLE void sendAll();
    Q_INVOKABLE void accept(const QString &id);
    Q_INVOKABLE void reject(const QString &id);
    Q_INVOKABLE void remove(const QString &id);
    // A fill-in's proposal to change ("warmer"), or a question's follow-up: added, and sent.
    Q_INVOKABLE void refine(const QString &id, const QString &text);
    // The request whose call holds a position of a file, or an empty map.
    Q_INVOKABLE QVariantMap requestAt(const QString &path, int position) const;

    // The MCP server's name, and its tools (for tests too).
    [[nodiscard]] QString socketName() const { return server_.name(); }
    [[nodiscard]] AiServer::Outcome callTool(const QString &tool, const QJsonObject &arguments);

  signals:
    void requestsChanged();
    void stateChanged();
    void historyChanged();

  private:
    struct Found {
        QString path;
        text::AiCall call;
    };
    [[nodiscard]] static QString idOf(const QString &path, const text::AiCall &call);
    [[nodiscard]] static QJsonArray tools();
    [[nodiscard]] std::optional<Found> find(const QString &id) const;
    void opened();
    void refresh();
    bool rewrite(const Found &found, const QString &text);
    void run();
    void ran(const QString &error, const QString &session);
    void record(const QString &event, const Found &found, const QString &text = {});
    [[nodiscard]] QJsonArray openRequests() const;
    [[nodiscard]] QJsonObject projectInfo() const;
    AiServer::Outcome answer(const QString &id, const QString &text, text::AiCall::Kind kind);

    project::Project &project_;
    AppSettings &settings_;
    AiHistory history_;
    AiRunner runner_;
    AiServer server_;
    std::function<QJsonArray()> diagnostics_;
    QSet<QString> sent_; // sent and not answered yet
    bool again_{false};  // sent while a run was going: run again after it
    QVariantList requests_;
    QString lastError_;
    QTimer refreshTimer_;
};

} // namespace peertype::ui
