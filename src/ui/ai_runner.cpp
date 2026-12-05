#include "ui/ai_runner.hpp"

#include <QJsonDocument>
#include <QJsonObject>

namespace typstuff::ui {

AiRunner::AiRunner(QObject *parent) : QObject(parent) {
    process_.setProcessChannelMode(QProcess::SeparateChannels);
    connect(&process_, &QProcess::finished, this, &AiRunner::ended);
    connect(&process_, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            emit finished(QStringLiteral("Could not start %1: is it installed and on the PATH?")
                              .arg(process_.program()),
                          {});
    });
}

AiRunner::~AiRunner() { stop(); }

QStringList AiRunner::commandFor(const QString &tool, const QString &custom, const QString &prompt,
                                 const QString &mcpConfig, const QString &session,
                                 const QString &model) {
    if (tool == QStringLiteral("custom")) {
        QStringList parts = QProcess::splitCommand(custom);
        for (QString &part : parts)
            part.replace(QStringLiteral("{prompt}"), prompt)
                .replace(QStringLiteral("{mcp_config}"), mcpConfig);
        return parts;
    }
    // Claude Code: one-shot, typstuff's tools allowed and anything else asked of the person
    // through typstuff's approve tool, its answer as JSON (with the session's id), the model
    // chosen, the project's session resumed.
    QStringList command{QStringLiteral("claude"),
                        QStringLiteral("-p"),
                        prompt,
                        QStringLiteral("--mcp-config"),
                        mcpConfig,
                        QStringLiteral("--allowedTools"),
                        QStringLiteral("mcp__typstuff__*"),
                        QStringLiteral("--permission-prompt-tool"),
                        QStringLiteral("mcp__typstuff__approve"),
                        QStringLiteral("--output-format"),
                        QStringLiteral("json")};
    if (!model.isEmpty())
        command << QStringLiteral("--model") << model;
    if (!session.isEmpty())
        command << QStringLiteral("--resume") << session;
    return command;
}

bool AiRunner::start(const QString &folder, const QStringList &command, QString &error) {
    if (busy()) {
        error = QStringLiteral("The assistant is still working on the last request.");
        return false;
    }
    if (command.isEmpty()) {
        error = QStringLiteral("No command is set for the assistant (AI → Tool).");
        return false;
    }
    process_.setWorkingDirectory(folder);
    process_.start(command.front(), command.mid(1));
    process_.closeWriteChannel(); // nothing comes on its input (Claude Code would wait for some)
    return true;
}

void AiRunner::stop() {
    if (!busy())
        return;
    process_.kill();
    process_.waitForFinished(2000);
}

void AiRunner::ended(int exitCode, QProcess::ExitStatus status) {
    const QByteArray out = process_.readAllStandardOutput();
    const QJsonObject answer = QJsonDocument::fromJson(out).object();
    const QString session = answer.value(QStringLiteral("session_id")).toString();
    QString error;
    if (status != QProcess::NormalExit || exitCode != 0) {
        const QString said = QString::fromUtf8(process_.readAllStandardError()).trimmed();
        error = QStringLiteral("%1 stopped (%2)%3")
                    .arg(process_.program())
                    .arg(exitCode)
                    .arg(said.isEmpty() ? QString() : QStringLiteral(": ") + said.right(300));
    } else if (answer.value(QStringLiteral("is_error")).toBool()) {
        error = answer.value(QStringLiteral("result")).toString().left(300);
    }
    emit finished(error, session);
}

} // namespace typstuff::ui
