#include "text/ai_calls.hpp"

#include <algorithm>

namespace typstuff::text {

namespace {

// After an opening `[` at `open`: the position of its closing `]`, or -1. Escaped characters
// (`\]`) and nested brackets count as text.
qsizetype closingBracket(const QString &text, qsizetype open) {
    int depth = 0;
    for (qsizetype at = open; at < text.size(); ++at) {
        const QChar c = text[at];
        if (c == QLatin1Char('\\')) {
            ++at;
        } else if (c == QLatin1Char('[')) {
            ++depth;
        } else if (c == QLatin1Char(']') && --depth == 0) {
            return at;
        }
    }
    return -1;
}

qsizetype skipSpaces(const QString &text, qsizetype at) {
    while (at < text.size() && text[at].isSpace())
        ++at;
    return at;
}

// The call starting with its name's end at `at` (after `#ai` or `#ai-conversation`): its parts and
// end, or false.
bool readArguments(const QString &text, qsizetype at, AiCall &call) {
    if (at < text.size() && text[at] == QLatin1Char('[')) {
        const qsizetype close = closingBracket(text, at);
        if (close < 0)
            return false;
        call.parts << text.mid(at + 1, close - at - 1);
        call.end = close + 1;
        return true;
    }
    if (at >= text.size() || text[at] != QLatin1Char('('))
        return false;
    at = skipSpaces(text, at + 1);
    while (at < text.size() && text[at] == QLatin1Char('[')) {
        const qsizetype close = closingBracket(text, at);
        if (close < 0)
            return false;
        call.parts << text.mid(at + 1, close - at - 1);
        at = skipSpaces(text, close + 1);
        if (at < text.size() && text[at] == QLatin1Char(','))
            at = skipSpaces(text, at + 1);
    }
    if (at >= text.size() || text[at] != QLatin1Char(')') || call.parts.isEmpty())
        return false;
    call.end = at + 1;
    return true;
}

} // namespace

std::vector<AiCall> aiCalls(const QString &text) {
    std::vector<AiCall> calls;
    const QString name = QStringLiteral("#ai");
    for (qsizetype at = text.indexOf(name); at >= 0; at = text.indexOf(name, at + 1)) {
        if (at > 0 && text[at - 1] == QLatin1Char('\\'))
            continue; // `\#ai` is text
        AiCall call;
        call.start = at;
        qsizetype after = at + name.size();
        const QString conversation = QStringLiteral("-conversation");
        if (text.mid(after, conversation.size()) == conversation) {
            call.kind = AiCall::Kind::Conversation;
            after += conversation.size();
        }
        if (readArguments(text, after, call)) {
            calls.push_back(call);
            at = call.end - 1;
        }
    }
    return calls;
}

QString aiPartText(const QString &text) {
    std::vector<qsizetype> open;     // the `[` not closed yet
    std::vector<qsizetype> unpaired; // escaped in the end
    for (qsizetype at = 0; at < text.size(); ++at) {
        const QChar c = text[at];
        if (c == QLatin1Char('\\')) {
            if (at + 1 == text.size())
                unpaired.push_back(at);
            ++at;
        } else if (c == QLatin1Char('[')) {
            open.push_back(at);
        } else if (c == QLatin1Char(']')) {
            if (open.empty())
                unpaired.push_back(at);
            else
                open.pop_back();
        }
    }
    unpaired.insert(unpaired.end(), open.begin(), open.end());
    std::sort(unpaired.begin(), unpaired.end());
    QString out = text;
    for (auto at = unpaired.rbegin(); at != unpaired.rend(); ++at)
        out.insert(*at, QLatin1Char('\\'));
    return out;
}

QString aiCallText(AiCall::Kind kind, const QStringList &parts) {
    const QString name = kind == AiCall::Kind::Conversation ? QStringLiteral("#ai-conversation")
                                                            : QStringLiteral("#ai");
    if (parts.size() == 1)
        return name + QLatin1Char('[') + parts.front() + QLatin1Char(']');
    QStringList blocks;
    for (const QString &part : parts)
        blocks << QLatin1Char('[') + part + QLatin1Char(']');
    return name + QLatin1Char('(') + blocks.join(QStringLiteral(", ")) + QLatin1Char(')');
}

} // namespace typstuff::text
