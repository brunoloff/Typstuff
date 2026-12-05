#include "latex/latex_editing.hpp"

#include <typstuff_latex.h>

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>

namespace typstuff::latex {
namespace {

// A pt_latex_* function's JSON, its string freed; null for none.
QJsonDocument take(char *json) {
    if (json == nullptr)
        return {};
    QJsonDocument found = QJsonDocument::fromJson(QByteArray(json));
    pt_string_free(json);
    return found;
}

Context::Mode modeOf(const QString &mode) {
    if (mode == QStringLiteral("math"))
        return Context::Mode::Math;
    if (mode == QStringLiteral("verbatim"))
        return Context::Mode::Verbatim;
    if (mode == QStringLiteral("comment"))
        return Context::Mode::Comment;
    return Context::Mode::Prose;
}

Catalog readCatalog() {
    const QJsonObject found = take(pt_latex_catalog()).object();
    Catalog read;
    for (const QJsonValue &v : found.value(QStringLiteral("commands")).toArray()) {
        const QJsonObject c = v.toObject();
        read.commands.push_back({c.value(QStringLiteral("name")).toString(),
                                 c.value(QStringLiteral("apply")).toString(),
                                 c.value(QStringLiteral("detail")).toString(),
                                 c.value(QStringLiteral("math")).toBool()});
    }
    for (const QJsonValue &v : found.value(QStringLiteral("environments")).toArray()) {
        const QJsonObject e = v.toObject();
        read.environments.push_back({e.value(QStringLiteral("name")).toString(),
                                     e.value(QStringLiteral("detail")).toString(),
                                     e.value(QStringLiteral("math")).toBool(),
                                     e.value(QStringLiteral("line")).toString()});
    }
    return read;
}

} // namespace

Context contextAt(const QString &text, qsizetype position) {
    const QByteArray utf8 = text.toUtf8();
    const QJsonObject found =
        take(pt_latex_context(utf8.constData(), static_cast<std::size_t>(utf8.size()),
                              static_cast<std::size_t>(std::max<qsizetype>(position, 0))))
            .object();
    Context context;
    context.mode = modeOf(found.value(QStringLiteral("mode")).toString());
    context.environment = found.value(QStringLiteral("environment")).toString();
    const QJsonObject command = found.value(QStringLiteral("command")).toObject();
    if (!command.isEmpty()) {
        context.command = command.value(QStringLiteral("name")).toString();
        context.commandStart = command.value(QStringLiteral("start")).toInteger();
        context.commandEnd = command.value(QStringLiteral("end")).toInteger();
    }
    const QJsonObject argument = found.value(QStringLiteral("argument")).toObject();
    if (!argument.isEmpty())
        context.argument = Argument{argument.value(QStringLiteral("command")).toString(),
                                    argument.value(QStringLiteral("index")).toInt(),
                                    argument.value(QStringLiteral("optional")).toBool(),
                                    argument.value(QStringLiteral("role")).toString(),
                                    argument.value(QStringLiteral("start")).toInteger(),
                                    argument.value(QStringLiteral("end")).toInteger()};
    return context;
}

std::vector<Defined> definitions(const QString &text) {
    const QByteArray utf8 = text.toUtf8();
    std::vector<Defined> found;
    const QJsonArray all =
        take(pt_latex_definitions(utf8.constData(), static_cast<std::size_t>(utf8.size()))).array();
    for (const QJsonValue &v : all) {
        const QJsonObject d = v.toObject();
        found.push_back(
            {d.value(QStringLiteral("defines")).toString() == QStringLiteral("environment"),
             d.value(QStringLiteral("name")).toString(),
             d.value(QStringLiteral("detail")).toString(),
             d.value(QStringLiteral("arguments")).toInt(),
             d.value(QStringLiteral("nameStart")).toInteger(),
             d.value(QStringLiteral("nameEnd")).toInteger(),
             d.value(QStringLiteral("start")).toInteger(),
             d.value(QStringLiteral("end")).toInteger()});
    }
    return found;
}

QVariantMap inspectAt(const QString &text, qsizetype position) {
    const QByteArray utf8 = text.toUtf8();
    return take(pt_latex_inspect(utf8.constData(), static_cast<std::size_t>(utf8.size()),
                                 static_cast<std::size_t>(std::max<qsizetype>(position, 0))))
        .object()
        .toVariantMap();
}

QVariantList preambleSettings(const QString &text) {
    const QByteArray utf8 = text.toUtf8();
    return take(pt_latex_preamble(utf8.constData(), static_cast<std::size_t>(utf8.size())))
        .array()
        .toVariantList();
}

QVariantList spacers(const QString &text) {
    static const QRegularExpression spacer(QStringLiteral(
        R"(\\(vspace|hspace)\*?\s*\{[^}\n]*\}|\\(smallskip|medskip|bigskip|newpage|clearpage|pagebreak)(?![A-Za-z@]))"));
    static const QRegularExpression comment(QStringLiteral(R"((^|[^\\])%)"));
    QVariantList found;
    for (auto it = spacer.globalMatch(text); it.hasNext();) {
        const QRegularExpressionMatch m = it.next();
        const qsizetype lineStart = text.lastIndexOf(QLatin1Char('\n'), m.capturedStart() - 1) + 1;
        if (comment.match(text.mid(lineStart, m.capturedStart() - lineStart)).hasMatch())
            continue;
        const QString command = m.captured(1).isEmpty() ? m.captured(2) : m.captured(1);
        const QString name = command == QStringLiteral("hspace")        ? QStringLiteral("h")
                             : command.endsWith(QStringLiteral("skip")) ? QStringLiteral("v")
                             : command == QStringLiteral("vspace") ? QStringLiteral("v")
                                                                   : QStringLiteral("pagebreak");
        found.append(QVariantMap{
            {QStringLiteral("name"), name},
            {QStringLiteral("range"), QVariantMap{{QStringLiteral("start"), m.capturedStart()},
                                                  {QStringLiteral("end"), m.capturedEnd()}}}});
    }
    return found;
}

QString aiPackage() { return QString::fromUtf8(pt_latex_ai_package()); }

const Catalog &catalog() {
    static const Catalog read = readCatalog();
    return read;
}

} // namespace typstuff::latex
