// LaTeX's AI requests (ai_calls.hpp): `\ai{question}{answer}…` and `\aiconversation{…}…`, read as
// typstuff.sty's macros read them: the brace groups right after the command, spaces and one line
// break between them (as \@ifnextchar skips), a blank line ending them.

#include "text/ai_calls.hpp"

#include <QRegularExpression>

namespace typstuff::text {
namespace {

// Where the group opening at `open` closes (after its `}`), its escaped braces left alone; -1
// when it does not close.
qsizetype groupEnd(const QString &text, qsizetype open) {
    int depth = 0;
    for (qsizetype i = open; i < text.size(); ++i) {
        const QChar c = text[i];
        if (c == QLatin1Char('\\'))
            ++i;
        else if (c == QLatin1Char('{'))
            ++depth;
        else if (c == QLatin1Char('}') && --depth == 0)
            return i + 1;
    }
    return -1;
}

// The next group's `{` after `at`, past spaces and at most one line break; -1 when none comes.
qsizetype nextGroup(const QString &text, qsizetype at) {
    bool newline = false;
    for (qsizetype i = at; i < text.size(); ++i) {
        const QChar c = text[i];
        if (c == QLatin1Char('{'))
            return i;
        if (c == QLatin1Char('\n') && !newline)
            newline = true;
        else if (c != QLatin1Char(' ') && c != QLatin1Char('\t'))
            return -1;
    }
    return -1;
}

// Whether the command at `at` is being defined (`\newcommand\ai{…}`, typstuff.sty's own), not
// called.
bool defined(const QString &text, qsizetype at) {
    static const QRegularExpression definer(
        QStringLiteral(R"(\\(?:(?:re)?newcommand|providecommand|def|let)\*?\s*\{?\s*$)"));
    return definer.match(text.left(at)).hasMatch();
}

// Whether `at` is in a comment: a `%` (not `\%`) before it on its line.
bool commented(const QString &text, qsizetype at) {
    static const QRegularExpression percent(QStringLiteral(R"((^|[^\\])%)"));
    const qsizetype lineStart = text.lastIndexOf(QLatin1Char('\n'), at - 1) + 1;
    return percent.match(text.mid(lineStart, at - lineStart)).hasMatch();
}

} // namespace

std::vector<AiCall> latexAiCalls(const QString &text) {
    static const QRegularExpression command(
        QStringLiteral(R"(\\(aiconversation|ai)(?![A-Za-z@]))"));
    std::vector<AiCall> calls;
    for (auto it = command.globalMatch(text); it.hasNext();) {
        const QRegularExpressionMatch found = it.next();
        if (commented(text, found.capturedStart()) || defined(text, found.capturedStart()))
            continue;
        AiCall call{found.captured(1) == QStringLiteral("ai") ? AiCall::Kind::Question
                                                              : AiCall::Kind::Conversation,
                    found.capturedStart(),
                    found.capturedEnd(),
                    {}};
        bool closed = true;
        for (qsizetype open = nextGroup(text, call.end); open >= 0;
             open = nextGroup(text, call.end)) {
            const qsizetype end = groupEnd(text, open);
            if (end < 0) {
                closed = false;
                break;
            }
            call.parts << text.mid(open + 1, end - open - 2);
            call.end = end;
        }
        if (closed)
            calls.push_back(call);
    }
    return calls;
}

QString latexAiPartText(const QString &text) {
    QString out;
    int open = 0;
    for (qsizetype i = 0; i < text.size(); ++i) {
        const QChar c = text[i];
        if (c == QLatin1Char('\\') && i + 1 < text.size()) {
            out += c;
            out += text[++i];
            continue;
        }
        if (c == QLatin1Char('}') && open == 0) {
            out += QStringLiteral("\\}"); // a closer without its opener
            continue;
        }
        open += c == QLatin1Char('{') ? 1 : c == QLatin1Char('}') ? -1 : 0;
        out += c;
    }
    if (text.endsWith(QLatin1Char('\\')))
        out += QLatin1Char(' '); // `\ ` rather than an escaped closing brace
    // Openers left without their closers: escaped, last first.
    for (qsizetype i = out.size() - 1; open > 0 && i >= 0; --i)
        if (out[i] == QLatin1Char('{') && (i == 0 || out[i - 1] != QLatin1Char('\\'))) {
            out.insert(i, QLatin1Char('\\'));
            --open;
        }
    return out;
}

QString latexAiCallText(AiCall::Kind kind, const QStringList &parts) {
    QString out = kind == AiCall::Kind::Question ? QStringLiteral("\\ai")
                                                 : QStringLiteral("\\aiconversation");
    for (const QString &part : parts.isEmpty() ? QStringList{QString()} : parts)
        out += QLatin1Char('{') + part + QLatin1Char('}');
    return out;
}

} // namespace typstuff::text
