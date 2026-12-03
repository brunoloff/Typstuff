#pragma once

#include <QJsonObject>
#include <QString>
#include <QVariantList>

namespace typstuff::ui {

// A project's AI history (docs/ai.md): under .typstuff/ai/ in its folder, every request,
// proposal, answer and outcome, one JSON object a line (history.jsonl). Local only (the
// default: the folder has a .gitignore of everything) or shared (only this computer's own
// files are ignored, and the history goes into the project's commits). The tool's session id
// (session.json) and typstuff's MCP setup (mcp.json) are always this computer's own.
class AiHistory {
  public:
    // The project folder; empty for none.
    void setFolder(const QString &folder);
    [[nodiscard]] QString folder() const { return folder_; }

    // Adds an event, its time set; written at once.
    void add(QJsonObject event);
    // The latest events, newest first.
    [[nodiscard]] QVariantList recent(int count) const;
    // The history file's path in the project (for committing it) and its text.
    [[nodiscard]] static QString relativePath();
    [[nodiscard]] QString text() const;

    [[nodiscard]] bool shared() const;
    void setShared(bool shared);

    [[nodiscard]] QString session() const;
    void setSession(const QString &session);

    // Writes the MCP setup for a tool (the relay, with the socket's name); its path.
    [[nodiscard]] QString writeMcpConfig(const QString &program, const QString &socket) const;

  private:
    [[nodiscard]] QString file(const QString &name) const;
    void ensureFolder() const;
    QString folder_;
};

} // namespace typstuff::ui
