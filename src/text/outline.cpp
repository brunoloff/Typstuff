#include "text/outline.hpp"

#include <QDir>
#include <QFileInfo>
#include <QRegularExpression>

#include <algorithm>
#include <optional>
#include <set>
#include <utility>

namespace typstuff::text {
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
const QRegularExpression captionPattern(QStringLiteral("caption\\s*:\\s*\\["));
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

// Markup as plain text, for the outline's rows: math without its dollars (its source kept,
// "C_8"), strong and emphasis without their marks, a call's content without the call
// (#emph[x]: "x") and a call with none left out, escapes as the characters they stand for.
QString plainMarkup(const QString &markup) {
    static const QRegularExpression call(QStringLiteral("#[\\w.-]+(\\([^()]*\\))?"));
    QString out;
    bool math = false;
    for (qsizetype i = 0; i < markup.size(); ++i) {
        const QChar c = markup[i];
        if (c == QLatin1Char('\\') && i + 1 < markup.size())
            out += markup[++i];
        else if (c == QLatin1Char('$'))
            math = !math;
        else if (math)
            out += c;
        else if (c == QLatin1Char('#'))
            i += std::max<qsizetype>(0, call.matchView(markup, i, QRegularExpression::NormalMatch,
                                                         QRegularExpression::AnchorAtOffsetMatchOption)
                                            .capturedLength() - 1);
        else if (!QStringLiteral("*_[]").contains(c))
            out += c;
    }
    return out.simplified();
}

// The content of the brackets opened just before `from`, up to the one that closes them (the
// rest of the text if none does).
QString bracketed(const QString &text, qsizetype from) {
    int depth = 1;
    for (qsizetype i = from; i < text.size(); ++i) {
        if (text[i] == QLatin1Char('\\'))
            ++i;
        else if (text[i] == QLatin1Char('[') || text[i] == QLatin1Char(']'))
            depth += text[i] == QLatin1Char('[') ? 1 : -1;
        if (depth == 0)
            return text.mid(from, i - from);
    }
    return text.mid(from);
}

// A figure's caption (as plain text), which is often lines after its #figure( (up to the next
// figure, or a few lines on); else what it is (a theorem made as a figure: its supplement, "Lemma", or its
// kind), else "Figure".
QString figureText(const QString &text, qsizetype from) {
    static const QRegularExpression supplement(QStringLiteral("^#figure\\s*\\([^\\n]*?supplement\\s*:\\s*\\[([^\\]]+)\\]"));
    static const QRegularExpression kind(QStringLiteral("^#figure\\s*\\([^\\n]*?kind\\s*:\\s*\"(\\w+)\""));
    constexpr qsizetype reach = 2000;
    const qsizetype next = text.indexOf(figurePattern, from + 1);
    const QString span = text.mid(from, (next < 0 ? from + reach : std::min(next, from + reach)) - from);
    if (const auto caption = captionPattern.match(span); caption.hasMatch())
        return plainMarkup(bracketed(span, caption.capturedEnd()));
    if (const auto named = supplement.match(span); named.hasMatch())
        return plainMarkup(named.captured(1));
    if (const auto kinded = kind.match(span); kinded.hasMatch())
        return kinded.captured(1).left(1).toUpper() + kinded.captured(1).mid(1);
    return QStringLiteral("Figure");
}

// A slide made by a call (#slide, #title-slide, #focus-slide… as slide packages name them).
const QRegularExpression slidePattern(QStringLiteral("^\\s*#([\\w-]*slide)\\s*[(\\[]"));
const QRegularExpression slideTitlePattern(QStringLiteral("title\\s*:\\s*\\[([^\\]]*)\\]"));
const QRegularExpression slideBodyPattern(QStringLiteral("[)]?\\s*\\[([^\\]]*)\\]"));

// Where the bracket opened at open closes (on later lines too), or -1.
qsizetype closeOf(const QString &text, qsizetype open) {
    int depth = 0;
    for (qsizetype i = open; i < text.size(); ++i) {
        const QChar c = text[i];
        if (c == QLatin1Char('(') || c == QLatin1Char('['))
            ++depth;
        else if ((c == QLatin1Char(')') || c == QLatin1Char(']')) && --depth == 0)
            return i;
    }
    return -1;
}

// A call's arguments, from its "(" to the matching ")", or "".
QString argumentsAt(const QString &text, qsizetype open) {
    const qsizetype close = closeOf(text, open);
    return close < 0 ? QString() : text.mid(open + 1, close - open - 1);
}

// Code in a slide's body that shows no words of its own (#pause, #uncover("2-")), list marks.
const QRegularExpression bodyCodePattern(QStringLiteral("#[\\w.-]+(\\([^()]*\\))?"));
const QRegularExpression listMarkPattern(QStringLiteral("(^|\\n)\\s*([-+]|\\d+\\.)\\s"));

// The first words of a slide's body (its brackets after the arguments), markup taken away, or
// "" when it has none. bracket: the call's first "(" or "[".
QString slideWords(const QString &text, qsizetype bracket) {
    qsizetype at = text[bracket] == QLatin1Char('(') ? closeOf(text, bracket) + 1 : bracket;
    while (at > 0 && at < text.size() && text[at].isSpace())
        ++at;
    if (at <= 0 || at >= text.size() || text[at] != QLatin1Char('['))
        return {};
    QString body = argumentsAt(text, at).left(400);
    body.replace(listMarkPattern, QStringLiteral(" ")).remove(bodyCodePattern);
    for (const QChar mark : {QLatin1Char('['), QLatin1Char(']'), QLatin1Char('$'), QLatin1Char('*'),
                             QLatin1Char('_'), QLatin1Char('"'), QLatin1Char('\\')})
        body.replace(mark, QLatin1Char(' '));
    constexpr qsizetype shown = 5;
    const QStringList words = body.simplified().split(QLatin1Char(' '), Qt::SkipEmptyParts);
    const QString first = words.mid(0, shown).join(QLatin1Char(' '));
    return words.size() > shown ? first + QStringLiteral("…") : first;
}

// A slide's words for the outline: the title among its arguments, else the words in its
// brackets on the call's line, else "Untitled slide" (an empty title too: never an empty row);
// markup and code marks taken away.
QString slideText(const QString &text, qsizetype from, const QRegularExpressionMatch &slide,
                  const QString &line) {
    const qsizetype bracket = from + slide.capturedEnd() - 1;
    const QString arguments =
        text[bracket] == QLatin1Char('(') ? argumentsAt(text, bracket) : QString();
    auto found = slideTitlePattern.match(arguments);
    if (!found.hasMatch())
        found = slideBodyPattern.match(line.mid(slide.capturedEnd() - 1));
    const QString untitled = QStringLiteral("Untitled slide");
    if (!found.hasMatch())
        return untitled;
    QString words = found.captured(1);
    words.replace(QLatin1Char('\\'), QLatin1Char(' '));
    for (const QChar mark :
         {QLatin1Char('#'), QLatin1Char('"'), QLatin1Char('_'), QLatin1Char('*')})
        words.remove(mark);
    words = words.simplified();
    return words.isEmpty() ? untitled : words;
}

// Where in a file an entry is read: its text and the line's place.
struct Reading {
    const QString &path;
    const QString &text;
    qsizetype position;
    int number;
};

// A slide's entry: a title or front slide opens a part, the others are slides in it.
OutlineEntry slideEntry(const Reading &at, const QRegularExpressionMatch &slide,
                        const QString &line) {
    const QString name = slide.captured(1);
    const bool inPart = name == QStringLiteral("slide") || name == QStringLiteral("focus-slide");
    return {OutlineEntry::Kind::Heading,
            at.path,
            at.position,
            at.number,
            inPart ? 2 : 1,
            slideText(at.text, at.position, slide, line),
            true,
            slideWords(at.text, at.position + slide.capturedEnd() - 1)};
}

// Slides of one title in a row (an animation's steps written out as slides) read "Title (2/3)"
// and keep the first words of their bodies to tell them apart; a slide of its own keeps neither.
void numberRepeats(std::vector<OutlineEntry> &entries) {
    std::vector<std::size_t> run; // the slides of one title so far, as indexes into entries
    const auto close = [&entries, &run] {
        for (std::size_t k = 0; k < run.size(); ++k) {
            OutlineEntry &entry = entries[run[k]];
            if (run.size() > 1)
                entry.text += QStringLiteral(" (%1/%2)").arg(k + 1).arg(run.size());
            else
                entry.detail.clear();
        }
        run.clear();
    };
    for (std::size_t i = 0; i < entries.size(); ++i) {
        if (entries[i].kind != OutlineEntry::Kind::Heading)
            continue;
        if (!run.empty() && (!entries[i].slide || entries[i].text != entries[run.front()].text))
            close();
        if (entries[i].slide)
            run.push_back(i);
    }
    close();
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
                entries.push_back(slideEntry({path, text, position, number}, slide, line));
            else if (const auto figure = figurePattern.match(line); figure.hasMatch())
                entries.push_back({OutlineEntry::Kind::Figure, path, position, number, 0,
                                   figureText(text, position + figure.capturedStart())});
            addLabels(entries, path, line, position, number);
        }
        position += line.size() + 1;
    }
    numberRepeats(entries);
    return entries;
}

std::vector<OutlineEntry> outlineOf(const std::map<QString, QString> &texts,
                                    const QString &mainFile,
                                    const std::function<bool(const QString &)> &isSource) {
    std::vector<OutlineEntry> entries;
    std::set<QString> listed;
    appendWithIncludes(texts, mainFile, entries, listed);
    for (const auto &[path, text] : texts)
        if (isSource(path) && !listed.contains(path) && !text.contains(templatePattern))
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

} // namespace typstuff::text
