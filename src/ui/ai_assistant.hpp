#pragma once

#include "project/project.hpp"
#include "text/ai_calls.hpp"
#include "ui/ai_chat.hpp"
#include "ui/ai_history.hpp"
#include "ui/ai_runner.hpp"
#include "ui/ai_server.hpp"
#include "ui/app_settings.hpp"

#include <QJsonArray>
#include <QList>
#include <QObject>
#include <QSet>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

#include <functional>
#include <optional>

namespace typstuff::ui {

// The AI assistant (docs/ai.md): the requests written in the project's files (`#ai[…]`, a
// question shown as a badge, and `#ai-conversation[…]`, typeset on the page), sent to an agent
// tool run on demand, which answers through typstuff's MCP server with replies written into the
// request's call; and what you do with them (follow up, remove). The AI panel's conversation:
// messages typed there, the agent's replies, and the edits it proposes anywhere in the project,
// applied only once accepted. Its history is the project's.
class AiAssistant : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("The workspace has one")
    // [{id, kind ("question" or "conversation"), path, line, start, end, parts, status}], status
    // "new", "working" or "answered" (its last part is an answer).
    Q_PROPERTY(QVariantList requests READ requests NOTIFY requestsChanged)
    Q_PROPERTY(bool working READ working NOTIFY stateChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY stateChanged)
    Q_PROPERTY(bool historyShared READ historyShared WRITE setHistoryShared NOTIFY historyChanged)
    Q_PROPERTY(QVariantList history READ history NOTIFY historyChanged)
    // The conversation: the history's latest events, oldest first.
    Q_PROPERTY(QVariantList thread READ thread NOTIFY historyChanged)
    // The proposed edits waiting for an answer: [{id, path, line, position, oldText, newText}].
    Q_PROPERTY(QVariantList edits READ edits NOTIFY editsChanged)
    // What the agent asks permission for, waiting for the person: [{id, tool, text}]
    // (ai_permissions.cpp).
    Q_PROPERTY(QVariantList permissions READ permissions NOTIFY permissionsChanged)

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
    [[nodiscard]] QVariantList thread() const;
    [[nodiscard]] QVariantList edits() const;
    [[nodiscard]] QVariantList permissions() const;
    // The history file and its text, to commit with the project when shared; none else.
    [[nodiscard]] std::optional<std::pair<QString, QString>> sharedHistory() const;

    Q_INVOKABLE void send(const QString &id);
    Q_INVOKABLE void sendAll();
    Q_INVOKABLE void remove(const QString &id);
    // A follow-up question: added to the thread, and sent.
    Q_INVOKABLE void refine(const QString &id, const QString &text);
    // A request's own text (its prompt, or a question's first) written anew, the rest kept: the
    // request's id after it (an id follows that text), or empty when it is not found.
    Q_INVOKABLE QString setPrompt(const QString &id, const QString &text);
    // The request whose call holds a position of a file, or an empty map.
    Q_INVOKABLE QVariantMap requestAt(const QString &path, int position) const;
    // A message from the AI panel, with where the person was (the file, the cursor and the
    // selected text): sent to the tool.
    Q_INVOKABLE void ask(const QString &text, const QString &path, int position,
                         const QString &selection);
    // An error to fix (its message, and where it is): asked with its text as the selection.
    Q_INVOKABLE void askToFix(const QString &message, const QString &path, int start, int end);
    // A proposed edit applied (an ordinary edit, undoable), or dropped.
    Q_INVOKABLE void acceptEdit(const QString &id);
    Q_INVOKABLE void rejectEdit(const QString &id);
    // Every proposed edit applied (each an edit of its own), or dropped.
    Q_INVOKABLE void acceptAllEdits();
    Q_INVOKABLE void rejectAllEdits();
    // The run going stopped: what was sent waits no more.
    Q_INVOKABLE void stop();
    // What the agent asked permission for, allowed (it goes on with it) or denied (it is told).
    Q_INVOKABLE void allow(const QString &id);
    Q_INVOKABLE void deny(const QString &id);

    // The MCP server's name, and its tools (for tests too).
    [[nodiscard]] QString socketName() const { return server_.name(); }
    [[nodiscard]] AiServer::Outcome callTool(const QString &tool, const QJsonObject &arguments);

  signals:
    void requestsChanged();
    void stateChanged();
    void historyChanged();
    void editsChanged();
    void permissionsChanged();
    // The agent asks permission: the app shows where it is asked.
    void permissionWanted();

  private:
    // A permission asked, with how to answer it.
    struct Asked {
        QString id;
        QString tool;
        QJsonObject input;
        AiServer::Reply reply;
    };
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
    void startRun();
    void run();
    void ran(const QString &error, const QString &session);
    void record(const QString &event, const Found &found, const QString &text = {});
    void note(QJsonObject entry);
    [[nodiscard]] QJsonArray openRequests() const;
    [[nodiscard]] QJsonArray chatRequests() const;
    AiServer::Outcome chatReply(const QString &text);
    AiServer::Outcome proposeEdit(const QJsonObject &arguments);
    [[nodiscard]] QString requestEditError(const QString &request, const QString &path,
                                           const QString &file, const QString &oldText) const;
    void restoreEdits();
    void decided(const QString &event, const AiEdit &edit);
    [[nodiscard]] QJsonObject projectInfo() const;
    AiServer::Outcome answer(const QString &id, const QString &text);
    void asked(const QJsonObject &arguments, AiServer::Reply reply);
    void decide(const QString &id, bool allowed);
    void forgetAsked();

    project::Project &project_;
    AppSettings &settings_;
    AiHistory history_;
    AiRunner runner_;
    AiServer server_;
    std::function<QJsonArray()> diagnostics_;
    QSet<QString> sent_;        // sent and not answered yet
    bool again_{false};         // sent while a run was going: run again after it
    QList<AiMessage> messages_; // asked and not answered yet
    QList<AiEdit> edits_;       // proposed and not accepted or rejected yet
    QList<Asked> asked_;        // permissions asked and not answered yet
    int askedCount_{0};
    QVariantList requests_;
    QString lastError_;
    QTimer refreshTimer_;
};

} // namespace typstuff::ui
