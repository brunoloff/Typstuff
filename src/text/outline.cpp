#include "text/outline.hpp"

#include <QDir>
#include <QFileInfo>
#include <QRegularExpression>

#include <algorithm>
#include <optional>
#include <set>
#include <utility>

namespace peertype::text {
namespace {

const QRegularExpression
    headingPattern(QStringLiteral("^\\s*(=+)\\s+(.*?)\\s*(<[\\w:.-]+>)?\\s*$"));
// #heading(level: 2, ...)[Title] or #heading[Title], on one line.
const QRegularExpression
    headingCallPattern(QStringLiteral("^\\s*#heading\\s*(?:\\(([^)]*)\\))?\\s*\\[(.*)\\]"));
const QRegularExpression levelPattern(QStringLiteral("level\\s*:\\s*(\\d+)"));
// A call with no text in it, such as #h(0.8em) between a heading's number and its words.
const QRegularExpression spacingCallPattern(QStringLiteral("#\\w+\\([^()\\[\\]]*\\)"));
const QRegularExpression figurePattern(QStringLiteral("#figure\\s*\\("));
const QRegularExpression captionPattern(QStringLiteral("caption\\s*:\\s*\\[([^\\]]*)\\]"));
// A label's name starts with a letter or "_" (math's <-> and <=> are arrows, not labels).
const QRegularExpression labelPattern(QStringLiteral("<([\\p{L}_][\\w:.-]*)>"));

void addLabels(std::vector<OutlineEntry> &entries, const QString &path, const QString &line,
               qsizetype position, int number) {
    auto matches = labelPattern.globalMatch(line);
    while (matches.hasNext()) {
        const auto match = matches.next();
        // A label passed to a function (#link(<x>), #ref(<x>), query(<x>)) uses one; only one
        // after content defines one.
        const QString before = line.left(match.capturedStart()).trimmed();
        if (before.endsWith(QLatin1Char('(')) || before.endsWith(QLatin1Char(',')) ||
            before.endsWith(QLatin1Char(':')))
            continue;
        entries.push_back(
            {OutlineEntry::Kind::Label, path, position, number, 0, match.captured(1)});
    }
}

// A heading written as a call: its level (1 unless given) and its text as read.
std::optional<std::pair<int, QString>> headingCall(const QString &line) {
    const auto call = headingCallPattern.match(line);
    if (!call.hasMatch())
        return std::nullopt;
    const auto level = levelPattern.match(call.captured(1));
    QString text = call.captured(2);
    text.replace(spacingCallPattern, QStringLiteral(" "));
    return std::pair(level.hasMatch() ? level.captured(1).toInt() : 1, text.simplified());
}

// A figure's caption, which is often lines after its #figure( (up to the next figure, or a
// few lines on), else "Figure".
QString figureText(const QString &text, qsizetype from) {
    constexpr qsizetype reach = 2000;
    const qsizetype next = text.indexOf(figurePattern, from + 1);
    const QString span = text.mid(from, (next < 0 ? from + reach : std::min(next, from + reach)) - from);
    const auto caption = captionPattern.match(span);
    return caption.hasMatch() ? caption.captured(1).simplified() : QStringLiteral("Figure");
}

// A slide made by a call (#slide, #title-slide, #focus-slide… as slide packages name them).
const QRegularExpression slidePattern(QStringLiteral("^\\s*#([\\w-]*slide)\\s*[(\\[]"));
const QRegularExpression slideTitlePattern(QStringLiteral("title\\s*:\\s*\\[([^\\]]*)\\]"));
const QRegularExpression slideBodyPattern(QStringLiteral("[)]?\\s*\\[([^\\]]*)\\]"));

// A call's arguments, from its "(" to the matching ")" (on later lines too), or "".
QString argumentsAt(const QString &text, qsizetype open) {
    int depth = 0;
    for (qsizetype i = open; i < text.size(); ++i) {
        const QChar c = text[i];
        if (c == QLatin1Char('(') || c == QLatin1Char('['))
            ++depth;
        else if ((c == QLatin1Char(')') || c == QLatin1Char(']')) && --depth == 0)
            return text.mid(open + 1, i - open - 1);
    }
    return {};
}

// A slide's words for the outline: the title among its arguments, else the words in its
// brackets on the call's line, else the call's name; markup and code marks taken away.
QString slideText(const QString &text, qsizetype from, const QRegularExpressionMatch &slide,
                  const QString &line) {
    const qsizetype bracket = from + slide.capturedEnd() - 1;
    const QString arguments =
        text[bracket] == QLatin1Char('(') ? argumentsAt(text, bracket) : QString();
    auto found = slideTitlePattern.match(arguments);
    if (!found.hasMatch())
        found = slideBodyPattern.match(line.mid(slide.capturedEnd() - 1));
    if (!found.hasMatch())
        return QStringLiteral("Slide");
    QString words = found.captured(1);
    words.replace(QLatin1Char('\\'), QLatin1Char(' '));
    for (const QChar mark :
         {QLatin1Char('#'), QLatin1Char('"'), QLatin1Char('_'), QLatin1Char('*')})
        words.remove(mark);
    return words.simplified();
}

// Where in a file an entry is read: its text and the line's place.
struct Reading {
    const QString &path;
    const QString &text;
    qsizetype position;
    int number;
};

// A slide's entry: a title or front slide opens a part, the others are slides in it. A title
// the slides just before had too (an animation's steps written out as slides) gets a number.
OutlineEntry slideEntry(const std::vector<OutlineEntry> &entries, const Reading &at,
                        const QRegularExpressionMatch &slide, const QString &line) {
    const QString name = slide.captured(1);
    const bool inPart = name == QStringLiteral("slide") || name == QStringLiteral("focus-slide");
    const QString title = slideText(at.text, at.position, slide, line);
    int repeats = 1;
    for (auto it = entries.rbegin(); it != entries.rend(); ++it) {
        if (it->kind != OutlineEntry::Kind::Heading)
            continue;
        if (it->text != title && !it->text.startsWith(title + QStringLiteral(" · ")))
            break;
        ++repeats;
    }
    const QString text =
        repeats > 1 ? title + QStringLiteral(" · ") + QString::number(repeats) : title;
    return {OutlineEntry::Kind::Heading, at.path, at.position, at.number, inPart ? 2 : 1, text};
}

// A file that applies a template to itself (a bare "#show:") is a document of its own, such
// as an example beside the main one: not part of the main document's outline.
const QRegularExpression templatePattern(QStringLiteral("(^|\\n)#show\\s*:"));

const QRegularExpression includePattern(QStringLiteral("^\\s*#include\\s+\"([^\"]+)\""));

// The project path an #include in `from` names: relative to from's folder, or to the
// project's root when it starts with "/".
QString includedPath(const QString &from, const QString &target) {
    if (target.startsWith(QLatin1Char('/')))
        return QDir::cleanPath(target.mid(1));
    const QString folder = QFileInfo(from).path();
    return QDir::cleanPath(folder == QStringLiteral(".") ? target : folder + QLatin1Char('/') + target);
}

// A file's entries with each file it includes put where its #include is, as the document
// reads; a file is listed once (an include cycle stops).
void appendWithIncludes(const std::map<QString, QString> &texts, const QString &path,
                        std::vector<OutlineEntry> &entries, std::set<QString> &listed) {
    const auto file = texts.find(path);
    if (file == texts.end() || !listed.insert(path).second)
        return;
    const std::vector<OutlineEntry> own = outlineOf(path, file->second);
    auto next = own.begin();
    qsizetype position = 0;
    for (const QString &line : file->second.split(QLatin1Char('\n'))) {
        if (const auto include = includePattern.match(line); include.hasMatch()) {
            for (; next != own.end() && next->position <= position; ++next)
                entries.push_back(*next);
            appendWithIncludes(texts, includedPath(path, include.captured(1)), entries, listed);
        }
        position += line.size() + 1;
    }
    entries.insert(entries.end(), next, own.end());
}

} // namespace

std::vector<OutlineEntry> outlineOf(const QString &path, const QString &text) {
    std::vector<OutlineEntry> entries;
    bool inRaw = false;
    qsizetype position = 0;
    int number = 0;
    for (const QString &line : text.split(QLatin1Char('\n'))) {
        ++number;
        const QString trimmed = line.trimmed();
        if (trimmed.startsWith(QStringLiteral("```")))
            inRaw = !inRaw;
        else if (!inRaw && !trimmed.startsWith(QStringLiteral("//"))) {
            const auto heading = headingPattern.match(line);
            const auto call = heading.hasMatch() ? std::nullopt : headingCall(line);
            if (heading.hasMatch())
                entries.push_back({OutlineEntry::Kind::Heading, path, position, number,
                                   static_cast<int>(heading.captured(1).size()),
                                   heading.captured(2)});
            else if (call)
                entries.push_back({OutlineEntry::Kind::Heading, path, position, number, call->first,
                                   call->second});
            else if (const auto slide = slidePattern.match(line); slide.hasMatch())
                entries.push_back(slideEntry(entries, {path, text, position, number}, slide, line));
            else if (const auto figure = figurePattern.match(line); figure.hasMatch())
                entries.push_back({OutlineEntry::Kind::Figure, path, position, number, 0,
                                   figureText(text, position + figure.capturedStart())});
            addLabels(entries, path, line, position, number);
        }
        position += line.size() + 1;
    }
    return entries;
}

std::vector<OutlineEntry> outlineOf(const std::map<QString, QString> &texts,
                                    const QString &mainFile) {
    std::vector<OutlineEntry> entries;
    std::set<QString> listed;
    appendWithIncludes(texts, mainFile, entries, listed);
    for (const auto &[path, text] : texts)
        if (path.endsWith(QStringLiteral(".typ")) && !listed.contains(path) &&
            !text.contains(templatePattern))
            appendWithIncludes(texts, path, entries, listed); // those not included, by path
    return entries;
}

int sectionAt(const std::vector<OutlineEntry> &entries, const QString &path, qsizetype position) {
    int found = -1;
    for (std::size_t i = 0; i < entries.size(); ++i) {
        const OutlineEntry &entry = entries[i];
        if (entry.path == path && entry.kind == OutlineEntry::Kind::Heading &&
            entry.position <= position)
            found = static_cast<int>(i);
    }
    return found;
}

namespace {

constexpr qsizetype previewLead = 8;

SearchHit hitAt(const QString &path, const QString &text, qsizetype at, qsizetype lineStart) {
    qsizetype lineEnd = text.indexOf(QLatin1Char('\n'), at);
    if (lineEnd < 0)
        lineEnd = text.size();
    const int line =
        static_cast<int>(QStringView(text).left(lineStart).count(QLatin1Char('\n'))) + 1;
    QString preview = text.mid(lineStart, lineEnd - lineStart);
    qsizetype matchStart = at - lineStart;
    const qsizetype indent = preview.size() - QStringView(preview).trimmed().size() > 0
                                 ? preview.indexOf(QStringView(preview).trimmed())
                                 : 0;
    if (matchStart - indent > previewLead) {
        const qsizetype cut = matchStart - previewLead;
        preview = QStringLiteral("…") + preview.mid(cut);
        matchStart = previewLead + 1;
    } else {
        preview = preview.mid(indent);
        matchStart -= indent;
    }
    return {path, at, line, preview, matchStart};
}

} // namespace

namespace {

// The lines of one text matching query, added to hits up to limit.
void searchText(const QString &path, const QString &text, const QString &query, int limit,
                std::vector<SearchHit> &hits) {
    qsizetype lastLine = -1;
    for (qsizetype at = text.indexOf(query, 0, Qt::CaseInsensitive);
         at >= 0 && static_cast<int>(hits.size()) < limit;
         at = text.indexOf(query, at + query.size(), Qt::CaseInsensitive)) {
        const qsizetype lineStart = at == 0 ? 0 : text.lastIndexOf(QLatin1Char('\n'), at - 1) + 1;
        if (lineStart == lastLine)
            continue; // one hit per line
        lastLine = lineStart;
        hits.push_back(hitAt(path, text, at, lineStart));
    }
}

} // namespace

std::vector<SearchHit> search(const std::map<QString, QString> &texts, const QString &query,
                              int limit, const QString &first) {
    std::vector<SearchHit> hits;
    if (query.trimmed().isEmpty())
        return hits;
    if (const auto current = texts.find(first); current != texts.end())
        searchText(current->first, current->second, query, limit, hits);
    for (const auto &[path, text] : texts)
        if (path != first)
            searchText(path, text, query, limit, hits);
    return hits;
}

} // namespace peertype::text
