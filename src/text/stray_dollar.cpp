#include "text/stray_dollar.hpp"

#include <algorithm>
#include <vector>

namespace peertype::text {

namespace {

// Past raw text starting at `at` (a run of backticks): after the same run closing it.
qsizetype pastRaw(const QString &text, qsizetype at, qsizetype end) {
    qsizetype ticks = 0;
    while (at + ticks < end && text[at + ticks] == QLatin1Char('`'))
        ++ticks;
    const QString fence(ticks, QLatin1Char('`'));
    const qsizetype close = text.indexOf(fence, at + ticks);
    return close < 0 || close >= end ? end : close + ticks;
}

// Past a comment starting at `at` ("//" to the line's end, "/*" to "*/").
qsizetype pastComment(const QString &text, qsizetype at, qsizetype end) {
    const bool line = text[at + 1] == QLatin1Char('/');
    const qsizetype close = text.indexOf(line ? QStringLiteral("\n") : QStringLiteral("*/"), at + 2);
    return close < 0 || close >= end ? end : (line ? close : close + 2);
}

// Whether a paragraph ends at `at` (a newline followed by a blank line).
bool paragraphBreak(const QString &text, qsizetype at, qsizetype end) {
    if (text[at] != QLatin1Char('\n'))
        return false;
    qsizetype next = at + 1;
    while (next < end && (text[next] == QLatin1Char(' ') || text[next] == QLatin1Char('\t')))
        ++next;
    return next < end && text[next] == QLatin1Char('\n');
}

} // namespace

std::optional<qsizetype> strayDollar(const QString &text, qsizetype reported) {
    const qsizetype end = std::min(reported, text.size());
    std::vector<qsizetype> dollars; // in the paragraph being read
    qsizetype at = 0;
    while (at < end) {
        const QChar c = text[at];
        if (c == QLatin1Char('\\')) {
            at += 2;
        } else if (c == QLatin1Char('`')) {
            at = pastRaw(text, at, end);
        } else if (c == QLatin1Char('/') && at + 1 < end &&
                   (text[at + 1] == QLatin1Char('/') || text[at + 1] == QLatin1Char('*'))) {
            at = pastComment(text, at, end);
        } else if (c == QLatin1Char('$')) {
            dollars.push_back(at++);
        } else if (paragraphBreak(text, at, end)) {
            if (dollars.size() % 2 == 1)
                return dollars.back();
            dollars.clear();
            ++at;
        } else {
            ++at;
        }
    }
    return std::nullopt; // the reported `$`'s own paragraph: it is the unclosed one
}

} // namespace peertype::text
