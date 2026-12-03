#include "text/drawings.hpp"

#include <QRegularExpression>

#include <algorithm>

namespace typstuff::text {
namespace {

// Just past a string's closing quote, from just after its opening one.
qsizetype stringEnd(const QString &text, qsizetype at) {
    for (; at < text.size(); ++at) {
        if (text[at] == QLatin1Char('\\'))
            ++at;
        else if (text[at] == QLatin1Char('"'))
            return at + 1;
    }
    return text.size();
}

// Just past a comment, from its `//` or `/*`.
qsizetype commentEnd(const QString &text, qsizetype at) {
    const bool line = text[at + 1] == QLatin1Char('/');
    const qsizetype end = text.indexOf(line ? QStringLiteral("\n") : QStringLiteral("*/"), at + 2);
    return end < 0 ? text.size() : line ? end : end + 2;
}

bool startsComment(const QString &text, qsizetype at) {
    return text[at] == QLatin1Char('/') && at + 1 < text.size()
           && (text[at + 1] == QLatin1Char('/') || text[at + 1] == QLatin1Char('*'));
}

// Where code from `from` ends. With an opener (from just after it): just past the bracket
// that closes it. Without (a function's body): at the end of the first line where no bracket
// is open, or at a closing bracket of what holds the definition. Strings and comments in code
// are passed over; in markup (inside [ ]) an escaped character is.
qsizetype codeEnd(const QString &text, qsizetype from, QChar opener) {
    QString open = opener.isNull() ? QString() : QString(opener);
    for (qsizetype at = from; at < text.size(); ++at) {
        const QChar c = text[at];
        const bool markup = open.endsWith(QLatin1Char('['));
        if (markup && c == QLatin1Char('\\')) {
            ++at;
        } else if (!markup && c == QLatin1Char('"')) {
            at = stringEnd(text, at + 1) - 1;
        } else if (!markup && startsComment(text, at)) {
            at = commentEnd(text, at) - 1;
        } else if (c == QLatin1Char('(') || c == QLatin1Char('[') || c == QLatin1Char('{')) {
            open.append(c);
        } else if (c == QLatin1Char(')') || c == QLatin1Char(']') || c == QLatin1Char('}')) {
            if (open.isEmpty())
                return at;
            open.chop(1);
            if (open.isEmpty() && !opener.isNull())
                return at + 1;
        } else if (c == QLatin1Char('\n') && open.isEmpty()) {
            return at;
        }
    }
    return text.size();
}

qsizetype skipSpaces(const QString &text, qsizetype at) {
    while (at < text.size() && text[at].isSpace())
        ++at;
    return at;
}

// The first (or with fromEnd, the last) match's start in [from, to).
std::optional<qsizetype> matchIn(const QRegularExpression &pattern, const QString &text,
                                 qsizetype from, qsizetype to, bool fromEnd) {
    std::optional<qsizetype> found;
    for (auto it = pattern.globalMatch(text, from); it.hasNext();) {
        const QRegularExpressionMatch m = it.next();
        if (m.capturedStart() >= to)
            break;
        found = m.capturedStart();
        if (!fromEnd)
            break;
    }
    return found;
}

} // namespace

std::optional<FunctionDefinition> functionAround(const QString &text, qsizetype position) {
    static const QRegularExpression let(QStringLiteral(R"((?<![\w.-])let\s+([A-Za-z_][\w-]*)\s*\()"));
    std::optional<FunctionDefinition> found;
    for (auto it = let.globalMatch(text); it.hasNext();) {
        const QRegularExpressionMatch m = it.next();
        if (m.capturedStart() > position)
            break;
        const qsizetype equals = skipSpaces(text, codeEnd(text, m.capturedEnd(), QLatin1Char('(')));
        if (equals >= text.size() || text[equals] != QLatin1Char('='))
            continue;
        const qsizetype end = codeEnd(text, skipSpaces(text, equals + 1), QChar());
        if (position < end) // a later one that holds it is inside this one: the innermost wins
            found = FunctionDefinition{m.captured(1), m.capturedStart(), end};
    }
    return found;
}

std::optional<qsizetype> callIn(const QString &text, const QString &name, qsizetype from,
                                qsizetype to, bool fromEnd) {
    from = std::clamp<qsizetype>(from, 0, text.size());
    to = std::clamp<qsizetype>(to, from, text.size());
    static const QRegularExpression any(QStringLiteral(R"(#[A-Za-z_][\w.-]*[(\[])"));
    std::optional<qsizetype> found;
    if (!name.isEmpty()) {
        const QRegularExpression named(QStringLiteral(R"((?<![\w.-]))")
                                       + QRegularExpression::escape(name) + QStringLiteral(R"(\s*[(\[])"));
        found = matchIn(named, text, from, to, fromEnd);
    }
    if (!found)
        found = matchIn(any, text, from, to, fromEnd);
    if (found && *found > 0 && text[*found - 1] == QLatin1Char('#'))
        return *found - 1;
    return found;
}

} // namespace typstuff::text
