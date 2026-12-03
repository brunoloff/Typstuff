#include "ui/ai_chat.hpp"
#include "ui/ai_runner.hpp"
#include "ui/ai_server.hpp"

#include <QJsonArray>

#include <gtest/gtest.h>

using namespace typstuff::ui;

// Claude Code's preset: one-shot, only typstuff's tools, JSON out, the session resumed.
TEST(AiRunner, ClaudeCodesCommand) {
    const QStringList fresh =
        AiRunner::commandFor(QStringLiteral("claude"), {}, QStringLiteral("do it"),
                             QStringLiteral("/p/.typstuff/ai/mcp.json"), {}, {});
    EXPECT_EQ(fresh, (QStringList{QStringLiteral("claude"), QStringLiteral("-p"), QStringLiteral("do it"),
                                  QStringLiteral("--mcp-config"), QStringLiteral("/p/.typstuff/ai/mcp.json"),
                                  QStringLiteral("--allowedTools"), QStringLiteral("mcp__typstuff__*"),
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
