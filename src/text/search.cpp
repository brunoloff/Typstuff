#include "text/search.hpp"

#include <algorithm>
#include <cstdint>

namespace typstuff::text {
namespace {

constexpr qsizetype previewLead = 8;   // about this much of the line before the match
constexpr qsizetype previewTrail = 60; // and at most this much after it

bool isWordCharacter(QChar c) { return c.isLetterOrNumber() || c == QLatin1Char('_'); }

Qt::CaseSensitivity caseOf(SearchOptions options) {
    return options.matchCase ? Qt::CaseSensitive : Qt::CaseInsensitive;
}

bool matchesAt(const QString &text, qsizetype at, const QString &query, SearchOptions options) {
    const qsizetype end = at + query.size();
    if (at < 0 || end > text.size() ||
        QStringView(text).mid(at, query.size()).compare(query, caseOf(options)) != 0)
        return false;
    return !options.wholeWord || ((at == 0 || !isWordCharacter(text[at - 1])) &&
                                  (end == text.size() || !isWordCharacter(text[end])));
}

// Where the preview starts: about previewLead before the match, moved on to the start of a
// word rather than cutting one (to the match itself if it has to).
qsizetype leadCut(const QString &line, qsizetype match) {
    qsizetype cut = match - previewLead;
    while (cut < match && !line[cut - 1].isSpace())
        ++cut;
    return cut;
}

// Where it ends: the line's end, or the last space before previewTrail after the match.
qsizetype trailCut(const QString &line, qsizetype matchEnd) {
    if (line.size() - matchEnd <= previewTrail)
        return line.size();
    const qsizetype space = line.lastIndexOf(QLatin1Char(' '), matchEnd + previewTrail);
    return space > matchEnd ? space : matchEnd + previewTrail;
}

SearchHit hitAt(const QString &path, const QString &text, qsizetype at, qsizetype length,
                qsizetype lineStart, int line) {
    qsizetype lineEnd = text.indexOf(QLatin1Char('\n'), at);
    if (lineEnd < 0)
        lineEnd = text.size();
    const QString whole = text.mid(lineStart, lineEnd - lineStart);
    const qsizetype match = at - lineStart;
    qsizetype indent = 0;
    while (indent < match && whole[indent].isSpace())
        ++indent;
    const qsizetype start = match - indent > previewLead ? leadCut(whole, match) : indent;
    const qsizetype end = trailCut(whole, match + length);
    const QString lead = start > indent ? QStringLiteral("…") : QString();
    const QString trail = end < whole.size() ? QStringLiteral("…") : QString();
    return {path, at, line, lead + whole.mid(start, end - start) + trail,
            match - start + lead.size()};
}

// The matches of query in one text (one per line unless everyMatch), added to hits up to limit.
void searchText(const QString &path, const QString &text, const QString &query, int limit,
                SearchOptions options, bool everyMatch, std::vector<SearchHit> &hits) {
    qsizetype lastLine = -1;
    qsizetype counted = 0; // the line numbers are counted up to here
    int line = 1;
    for (const qsizetype at : matchesIn(text, query, options)) {
        if (static_cast<int>(hits.size()) >= limit)
            return;
        const qsizetype lineStart = at == 0 ? 0 : text.lastIndexOf(QLatin1Char('\n'), at - 1) + 1;
        if (lineStart == lastLine && !everyMatch) {
            ++hits.back().onLine;
            continue;
        }
        lastLine = lineStart;
        line += static_cast<int>(
            QStringView(text).mid(counted, lineStart - counted).count(QLatin1Char('\n')));
        counted = lineStart;
        hits.push_back(hitAt(path, text, at, query.size(), lineStart, line));
    }
}

// The letter case a text is written in, for a replacement to follow.
enum class CaseShape : std::uint8_t {
    NoLetters,
    Lower,       // "prover"
    Capitalised, // "Prover", "A", "Hitting Times"
    Capitals,    // "PROVER"
    Mixed,       // "iPhone"
};

CaseShape caseShapeOf(const QString &text) {
    qsizetype letters = 0;
    qsizetype capitals = 0;
    bool firstCapital = false;
    for (const QChar c : text)
        if (c.isLetter()) {
            firstCapital = letters == 0 ? c.isUpper() : firstCapital;
            ++letters;
            capitals += c.isUpper() ? 1 : 0;
        }
    if (letters == 0)
        return CaseShape::NoLetters;
    if (capitals == 0)
        return CaseShape::Lower;
    if (letters > 1 && capitals == letters)
        return CaseShape::Capitals;
    return firstCapital ? CaseShape::Capitalised : CaseShape::Mixed;
}

// The text with its first letter a capital.
QString capitalised(QString text) {
    const auto at = std::find_if(text.begin(), text.end(), [](QChar c) { return c.isLetter(); });
    if (at != text.end())
        *at = at->toUpper();
    return text;
}

} // namespace

std::vector<qsizetype> matchesIn(const QString &text, const QString &query, SearchOptions options,
                                 int limit) {
    std::vector<qsizetype> found;
    if (query.isEmpty())
        return found;
    qsizetype at = text.indexOf(query, 0, caseOf(options));
    while (at >= 0 && static_cast<int>(found.size()) < limit) {
        const bool match = matchesAt(text, at, query, options);
        if (match)
            found.push_back(at);
        at = text.indexOf(query, at + (match ? query.size() : 1), caseOf(options));
    }
    return found;
}

std::vector<SearchHit> search(const std::map<QString, QString> &texts, const QString &query,
                              int limit, const QString &first, SearchOptions options,
                              bool everyMatch) {
    std::vector<SearchHit> hits;
    if (query.trimmed().isEmpty())
        return hits;
    if (const auto current = texts.find(first); current != texts.end())
        searchText(current->first, current->second, query, limit, options, everyMatch, hits);
    for (const auto &[path, text] : texts)
        if (path != first)
            searchText(path, text, query, limit, options, everyMatch, hits);
    return hits;
}

std::map<QString, int> matchCounts(const std::map<QString, QString> &texts, const QString &query,
                                   SearchOptions options) {
    std::map<QString, int> counts;
    if (query.trimmed().isEmpty())
        return counts;
    for (const auto &[path, text] : texts)
        if (const auto found = matchesIn(text, query, options); !found.empty())
            counts[path] = static_cast<int>(found.size());
    return counts;
}

QString caseLike(const QString &match, const QString &replacement) {
    switch (caseShapeOf(match)) {
    case CaseShape::Capitals:
        return replacement.toUpper();
    case CaseShape::Capitalised:
        return capitalised(replacement);
    case CaseShape::Lower: {
        // A plain word ("Refuter") follows a lowercase match; one with capitals inside it
        // ("LaTeX", "AC") is a name and stays as typed.
        const QString lower = replacement.toLower();
        const bool plain = replacement == lower || replacement == capitalised(lower);
        return plain ? lower : replacement;
    }
    default:
        return replacement;
    }
}

std::vector<TextEdit> replacementEdits(const QString &text, std::vector<qsizetype> positions,
                                       const QString &query, const QString &replacement,
                                       SearchOptions options) {
    std::sort(positions.rbegin(), positions.rend());
    std::vector<TextEdit> edits;
    qsizetype before = text.size(); // the edit after this one starts here: none may overlap it
    for (const qsizetype at : positions) {
        if (query.isEmpty() || at + query.size() > before || !matchesAt(text, at, query, options))
            continue;
        edits.push_back({at, at + query.size(),
                         options.matchCase ? replacement
                                           : caseLike(text.mid(at, query.size()), replacement)});
        before = at;
    }
    return edits;
}

} // namespace typstuff::text
