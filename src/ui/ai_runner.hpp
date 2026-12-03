#pragma once

#include <QObject>
#include <QProcess>
#include <QStringList>

namespace typstuff::ui {

// Runs the AI assistant's tool once for a request, in the project folder, with typstuff's MCP
// server set up for it (docs/ai.md, "Waking the agent": on demand). The tool is a preset
// ("claude": Claude Code's one-shot mode with the model chosen, its session resumed per project)
// or a custom command, where {prompt} and {mcp_config} are filled in.
class AiRunner : public QObject {
    Q_OBJECT

  public:
    explicit AiRunner(QObject *parent = nullptr);
    ~AiRunner() override;

    // The program and arguments for a run (for tests too): tool "claude" (with model, unless
    // empty) or "custom".
    [[nodiscard]] static QStringList commandFor(const QString &tool, const QString &custom,
                                                const QString &prompt, const QString &mcpConfig,
                                                const QString &session, const QString &model);
    // Starts a run; false (and error) when one is going or the command is empty.
    bool start(const QString &folder, const QStringList &command, QString &error);
    [[nodiscard]] bool busy() const { return process_.state() != QProcess::NotRunning; }
    void stop();

  signals:
    // A run ended: an error to show (empty when it went well), and Claude Code's session id
    // when it said one (to resume next time).
    void finished(const QString &error, const QString &session);

  private:
    void ended(int exitCode, QProcess::ExitStatus status);
    QProcess process_;
};

} // namespace typstuff::ui
