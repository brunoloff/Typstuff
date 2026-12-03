#include "ui/ai_history.hpp"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>

namespace typstuff::ui {

namespace {

const char *const kLocalIgnore = "*\n";
const char *const kSharedIgnore = "session.json\nmcp.json\n";

QByteArray readAll(const QString &path) {
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
}

void writeAll(const QString &path, const QByteArray &bytes, bool append = false) {
    QFile f(path);
    if (!f.open(append ? QIODevice::Append : QIODevice::WriteOnly | QIODevice::Truncate) ||
        f.write(bytes) < 0)
        qWarning("typstuff could not write %s: %s", qPrintable(path), qPrintable(f.errorString()));
}

} // namespace

void AiHistory::setFolder(const QString &folder) { folder_ = folder; }

QString AiHistory::relativePath() { return QStringLiteral(".typstuff/ai/history.jsonl"); }

QString AiHistory::file(const QString &name) const {
    return QDir(folder_).filePath(QStringLiteral(".typstuff/ai/") + name);
}

void AiHistory::ensureFolder() const {
    if (folder_.isEmpty())
        return;
    QDir().mkpath(QDir(folder_).filePath(QStringLiteral(".typstuff/ai")));
    if (!QFile::exists(file(QStringLiteral(".gitignore"))))
        writeAll(file(QStringLiteral(".gitignore")), kLocalIgnore); // local only, unless chosen
}

void AiHistory::add(QJsonObject event) {
    if (folder_.isEmpty())
        return;
    ensureFolder();
    event.insert(QStringLiteral("time"), QDateTime::currentDateTimeUtc().toString(Qt::ISODate));
    writeAll(file(QStringLiteral("history.jsonl")),
             QJsonDocument(event).toJson(QJsonDocument::Compact) + '\n', true);
}

QVariantList AiHistory::recent(int count) const {
    QVariantList out;
    const QList<QByteArray> lines = readAll(file(QStringLiteral("history.jsonl"))).split('\n');
    for (auto it = lines.rbegin(); it != lines.rend() && out.size() < count; ++it)
        if (const QJsonDocument line = QJsonDocument::fromJson(*it); line.isObject())
            out.append(line.object().toVariantMap());
    return out;
}

QString AiHistory::text() const {
    return QString::fromUtf8(readAll(file(QStringLiteral("history.jsonl"))));
}

bool AiHistory::shared() const {
    return !folder_.isEmpty() && readAll(file(QStringLiteral(".gitignore"))) == kSharedIgnore;
}

void AiHistory::setShared(bool shared) {
    if (folder_.isEmpty())
        return;
    ensureFolder();
    writeAll(file(QStringLiteral(".gitignore")), shared ? kSharedIgnore : kLocalIgnore);
}

QString AiHistory::session() const {
    return QJsonDocument::fromJson(readAll(file(QStringLiteral("session.json"))))
        .object()
        .value(QStringLiteral("session"))
        .toString();
}

void AiHistory::setSession(const QString &session) {
    if (folder_.isEmpty() || session.isEmpty())
        return;
    ensureFolder();
    writeAll(file(QStringLiteral("session.json")),
             QJsonDocument(QJsonObject{{QStringLiteral("session"), session}}).toJson());
}

QString AiHistory::writeMcpConfig(const QString &program, const QString &socket) const {
    ensureFolder();
    const QJsonObject server{{QStringLiteral("command"), program},
                             {QStringLiteral("args"), QJsonArray{QStringLiteral("--mcp"), socket}}};
    const QJsonObject config{
        {QStringLiteral("mcpServers"), QJsonObject{{QStringLiteral("typstuff"), server}}}};
    writeAll(file(QStringLiteral("mcp.json")), QJsonDocument(config).toJson());
    return file(QStringLiteral("mcp.json"));
}

} // namespace typstuff::ui
