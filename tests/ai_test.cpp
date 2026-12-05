#include "ui/ai_chat.hpp"
#include "ui/ai_permissions.hpp"
#include "ui/ai_runner.hpp"
#include "ui/ai_server.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QElapsedTimer>
#include <QJsonArray>
#include <QJsonDocument>
#include <QLocalSocket>

#include <gtest/gtest.h>

using namespace typstuff::ui;

// Claude Code's preset: one-shot, typstuff's tools allowed and the rest asked through its
// approve tool, JSON out, the session resumed.
TEST(AiRunner, ClaudeCodesCommand) {
    const QStringList fresh =
        AiRunner::commandFor(QStringLiteral("claude"), {}, QStringLiteral("do it"),
                             QStringLiteral("/p/.typstuff/ai/mcp.json"), {}, {});
    EXPECT_EQ(fresh, (QStringList{
                         QStringLiteral("claude"), QStringLiteral("-p"), QStringLiteral("do it"),
                         QStringLiteral("--mcp-config"), QStringLiteral("/p/.typstuff/ai/mcp.json"),
                         QStringLiteral("--allowedTools"), QStringLiteral("mcp__typstuff__*"),
                         QStringLiteral("--permission-prompt-tool"),
                         QStringLiteral("mcp__typstuff__approve"),
                         QStringLiteral("--output-format"), QStringLiteral("json")}));
    const QStringList resumed =
        AiRunner::commandFor(QStringLiteral("claude"), {}, QStringLiteral("x"), QStringLiteral("c"),
                             QStringLiteral("s1"), {});
    EXPECT_EQ(resumed.mid(resumed.size() - 2), (QStringList{QStringLiteral("--resume"), QStringLiteral("s1")}));
}

// The model chosen goes to Claude Code (before the session resumed); a custom command has its own.
TEST(AiRunner, ClaudeCodeWithTheModelChosen) {
    const QStringList command =
        AiRunner::commandFor(QStringLiteral("claude"), {}, QStringLiteral("x"), QStringLiteral("c"),
                             QStringLiteral("s1"), QStringLiteral("sonnet"));
    EXPECT_EQ(command.mid(command.size() - 4),
              (QStringList{QStringLiteral("--model"), QStringLiteral("sonnet"),
                           QStringLiteral("--resume"), QStringLiteral("s1")}));
    const QStringList custom =
        AiRunner::commandFor(QStringLiteral("custom"), QStringLiteral("codex exec {prompt}"),
                             QStringLiteral("x"), {}, {}, QStringLiteral("opus"));
    EXPECT_FALSE(custom.contains(QStringLiteral("--model")));
    EXPECT_FALSE(custom.contains(QStringLiteral("opus")));
}

// A custom command: split as a shell would, {prompt} and {mcp_config} filled in.
TEST(AiRunner, CustomCommand) {
    const QStringList command = AiRunner::commandFor(
        QStringLiteral("custom"), QStringLiteral("codex exec --config \"{mcp_config}\" {prompt}"),
        QStringLiteral("do it"), QStringLiteral("/p/m.json"), QStringLiteral("ignored"), {});
    EXPECT_EQ(command, (QStringList{QStringLiteral("codex"), QStringLiteral("exec"), QStringLiteral("--config"),
                                    QStringLiteral("/p/m.json"), QStringLiteral("do it")}));
    EXPECT_TRUE(AiRunner::commandFor(QStringLiteral("custom"), {}, QStringLiteral("x"), {}, {}, {})
                    .isEmpty());
}

// The MCP methods: initialize, tools/list, tools/call (through the handler), notifications
// unanswered, unknown methods refused.
TEST(AiServer, AnswersMcp) {
    AiServer server(QJsonArray{QJsonObject{{QStringLiteral("name"), QStringLiteral("echo")}}},
                    [](const QString &tool, const QJsonObject &args) {
                        return AiServer::Outcome{tool + QLatin1Char(':') + args.value(QStringLiteral("x")).toString()};
                    });
    const auto ask = [&server](const char *method, const QJsonObject &params = {}) {
        return server.answer({{QStringLiteral("jsonrpc"), QStringLiteral("2.0")},
                              {QStringLiteral("id"), 7},
                              {QStringLiteral("method"), QLatin1String(method)},
                              {QStringLiteral("params"), params}});
    };
    const QJsonObject init = ask("initialize", {{QStringLiteral("protocolVersion"), QStringLiteral("2025-03-26")}});
    EXPECT_EQ(init[QStringLiteral("id")].toInt(), 7);
    EXPECT_EQ(init[QStringLiteral("result")][QStringLiteral("protocolVersion")].toString(), QStringLiteral("2025-03-26"));
    EXPECT_EQ(ask("tools/list")[QStringLiteral("result")][QStringLiteral("tools")].toArray().size(), 1);
    const QJsonObject called = ask("tools/call", {{QStringLiteral("name"), QStringLiteral("echo")},
                                                  {QStringLiteral("arguments"), QJsonObject{{QStringLiteral("x"), QStringLiteral("hi")}}}});
    EXPECT_EQ(called[QStringLiteral("result")][QStringLiteral("content")][0][QStringLiteral("text")].toString(),
              QStringLiteral("echo:hi"));
    EXPECT_TRUE(server.answer({{QStringLiteral("method"), QStringLiteral("notifications/initialized")}}).isEmpty());
    EXPECT_EQ(ask("nope")[QStringLiteral("error")][QStringLiteral("code")].toInt(), -32601);
}

// A tool that answers later (approve, waiting for the person): its answer goes to the agent
// once given, under the call's id; an answer after the agent has gone does nothing.
TEST(AiServer, AToolAnswersLater) {
    AiServer server(QJsonArray{},
                    [](const QString &, const QJsonObject &) { return AiServer::Outcome{}; });
    AiServer::Reply reply;
    QJsonObject asked;
    server.answerLater(QStringLiteral("approve"),
                       [&](const QJsonObject &arguments, AiServer::Reply r) {
                           asked = arguments;
                           reply = std::move(r);
                       });
    const QString name =
        QStringLiteral("typstuff-test-later-%1").arg(QCoreApplication::applicationPid());
    ASSERT_TRUE(server.listen(name));
    QLocalSocket agent;
    agent.connectToServer(name);
    ASSERT_TRUE(agent.waitForConnected(2000));
    const QJsonObject call{
        {QStringLiteral("jsonrpc"), QStringLiteral("2.0")},
        {QStringLiteral("id"), 9},
        {QStringLiteral("method"), QStringLiteral("tools/call")},
        {QStringLiteral("params"),
         QJsonObject{{QStringLiteral("name"), QStringLiteral("approve")},
                     {QStringLiteral("arguments"),
                      QJsonObject{{QStringLiteral("tool_name"), QStringLiteral("Read")}}}}}};
    agent.write(QJsonDocument(call).toJson(QJsonDocument::Compact) + '\n');
    agent.flush();
    QElapsedTimer clock;
    clock.start();
    while (!reply && clock.elapsed() < 3000)
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
    ASSERT_TRUE(reply) << "the tool was called";
    EXPECT_EQ(asked.value(QStringLiteral("tool_name")).toString(), QStringLiteral("Read"));
    EXPECT_EQ(agent.bytesAvailable(), 0) << "nothing answered before the tool did";
    reply({QStringLiteral("{\"behavior\":\"allow\"}")});
    while (!agent.canReadLine() && clock.elapsed() < 6000) {
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
        agent.waitForReadyRead(20);
    }
    const QJsonObject answer = QJsonDocument::fromJson(agent.readLine()).object();
    EXPECT_EQ(answer[QStringLiteral("id")].toInt(), 9);
    EXPECT_EQ(answer[QStringLiteral("result")][QStringLiteral("content")][0][QStringLiteral("text")]
                  .toString(),
              QStringLiteral("{\"behavior\":\"allow\"}"));
    agent.disconnectFromServer();
    for (int i = 0; i < 10; ++i)
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
    reply({QStringLiteral("late")}); // the agent has gone: nothing to write to, nothing breaks
}

// What the agent asks permission for, in a few words: paths in the project relative to it,
// a parent folder's as ../, the home folder's from ~; commands and searches as they are.
TEST(AiPermission, SaysWhatTheAgentAsksFor) {
    const QString home = QDir::homePath();
    const QString folder = home + QStringLiteral("/talks/talk");
    const auto text = [&folder](const char *tool, const QJsonObject &input) {
        return aiPermissionText(QLatin1String(tool), input, folder);
    };
    EXPECT_EQ(
        text("Read", {{QStringLiteral("file_path"), folder + QStringLiteral("/../01.intro.tex")}}),
        QStringLiteral("Read ../01.intro.tex"));
    EXPECT_EQ(text("Read", {{QStringLiteral("file_path"), QStringLiteral("figures.typ")}}),
              QStringLiteral("Read figures.typ"));
    EXPECT_EQ(text("Write", {{QStringLiteral("file_path"), home + QStringLiteral("/notes/a.txt")}}),
              QStringLiteral("Write ~/notes/a.txt"));
    EXPECT_EQ(text("Bash", {{QStringLiteral("command"), QStringLiteral("ls ..")}}),
              QStringLiteral("Run: ls .."));
    EXPECT_EQ(text("Grep", {{QStringLiteral("pattern"), QStringLiteral("parity")},
                            {QStringLiteral("path"), folder + QStringLiteral("/..")}}),
              QStringLiteral("Search for “parity” in .."));
    EXPECT_EQ(text("Frobnicate", {{QStringLiteral("x"), 1}}),
              QStringLiteral("Frobnicate {\"x\":1}"));
}

// propose_edit's checks: a text file of the project, old_text there exactly once, a change.
TEST(AiEdit, OldTextOccursOnce) {
    const std::optional<QString> file = QStringLiteral("one two one");
    const QString path = QStringLiteral("main.typ");
    EXPECT_TRUE(aiEditError(file, path, QStringLiteral("two"), QStringLiteral("2")).isEmpty());
    EXPECT_TRUE(aiEditError(file, path, QStringLiteral("one two"), QStringLiteral("")).isEmpty());
    EXPECT_TRUE(aiEditError(file, path, QStringLiteral("one"), QStringLiteral("1"))
                    .contains(QStringLiteral("occurs 2 times")));
    EXPECT_TRUE(aiEditError(file, path, QStringLiteral("three"), QStringLiteral("3"))
                    .contains(QStringLiteral("does not occur")));
    EXPECT_TRUE(aiEditError(file, path, {}, QStringLiteral("x")).contains(QStringLiteral("empty")));
    EXPECT_TRUE(aiEditError(file, path, QStringLiteral("two"), QStringLiteral("two")).contains(QStringLiteral("same")));
    EXPECT_TRUE(aiEditError(std::nullopt, QStringLiteral("x.png"), QStringLiteral("a"), QStringLiteral("b"))
                    .contains(QStringLiteral("not a text file")));
}

// An edit an AI request asks for leaves the request's own call alone.
TEST(AiEdit, ARequestsEditLeavesTheRequestAlone) {
    const QString file = QStringLiteral("teh cat #ai[fix teh cat] ran");
    const qsizetype start = file.indexOf(QLatin1Char('#'));
    const qsizetype end = file.indexOf(QStringLiteral(" ran"));
    EXPECT_TRUE(aiRequestEditError(file, QStringLiteral("teh cat #"), start, end)
                    .contains(QStringLiteral("request itself")));
    EXPECT_TRUE(aiRequestEditError(file, QStringLiteral("] ran"), start, end)
                    .contains(QStringLiteral("request itself")));
    EXPECT_TRUE(aiRequestEditError(file, QStringLiteral("teh cat "), start, end).isEmpty());
    EXPECT_TRUE(aiRequestEditError(file, QStringLiteral(" ran"), start, end).isEmpty());
}
