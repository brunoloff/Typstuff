#include "latex/latex_syntax.hpp"

#include "typst/highlights.hpp"

#include <typstuff_latex.h>

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>

namespace typstuff::latex {
namespace {

// A pt_latex_* function's JSON for a text, its string freed; an empty array for none.
QJsonArray read(char *(*function)(const char *, size_t), const QString &text) {
    const QByteArray utf8 = text.toUtf8();
    char *json = function(utf8.constData(), static_cast<std::size_t>(utf8.size()));
    if (json == nullptr)
        return {};
    const QJsonArray found = QJsonDocument::fromJson(QByteArray(json)).array();
    pt_string_free(json);
    return found;
}

SyntaxEntry::Kind kindOf(const QString &kind) {
    if (kind == QStringLiteral("figure"))
        return SyntaxEntry::Kind::Figure;
    if (kind == QStringLiteral("label"))
        return SyntaxEntry::Kind::Label;
    if (kind == QStringLiteral("include"))
        return SyntaxEntry::Kind::Include;
    return SyntaxEntry::Kind::Heading;
}

} // namespace

std::vector<document::Highlight> highlight(const QString &text) {
    const QByteArray utf8 = text.toUtf8();
    return typst::takeHighlights(
        pt_latex_highlight(utf8.constData(), static_cast<std::size_t>(utf8.size())));
}

std::vector<SyntaxEntry> outline(const QString &text) {
    std::vector<SyntaxEntry> entries;
    for (const QJsonValue &value : read(pt_latex_outline, text)) {
        const QJsonObject e = value.toObject();
        entries.push_back({kindOf(e.value(QStringLiteral("kind")).toString()),
                           e.value(QStringLiteral("position")).toInteger(),
                           e.value(QStringLiteral("line")).toInt(),
                           e.value(QStringLiteral("level")).toInt(),
                           e.value(QStringLiteral("text")).toString(),
                           e.value(QStringLiteral("slide")).toBool()});
    }
    return entries;
}

std::vector<LabelName> labels(const QString &text) {
    std::vector<LabelName> names;
    for (const QJsonValue &value : read(pt_latex_labels, text)) {
        const QJsonObject l = value.toObject();
        names.push_back({l.value(QStringLiteral("name")).toString(),
                         l.value(QStringLiteral("start")).toInteger(),
                         l.value(QStringLiteral("end")).toInteger(),
                         l.value(QStringLiteral("command")).toInteger(),
                         l.value(QStringLiteral("definition")).toBool()});
    }
    return names;
}

std::vector<std::pair<qsizetype, qsizetype>> prose(const QString &text) {
    std::vector<std::pair<qsizetype, qsizetype>> ranges;
    for (const QJsonValue &value : read(pt_latex_prose, text))
        ranges.emplace_back(value.toArray().at(0).toInteger(), value.toArray().at(1).toInteger());
    return ranges;
}

QString documentLanguage(const QString &text) {
    const QByteArray utf8 = text.toUtf8();
    char *found = pt_latex_language(utf8.constData(), static_cast<std::size_t>(utf8.size()));
    if (found == nullptr)
        return {};
    QString language = QString::fromUtf8(found);
    pt_string_free(found);
    return language;
}

} // namespace typstuff::latex
