#pragma once

#include "text/labels.hpp"

#include <QString>

#include <map>
#include <vector>

namespace typstuff::text {

// How a query matches: letter case aside unless matchCase; anywhere, or only as a whole word
// (not inside a longer run of letters, digits and _).
struct SearchOptions {
    bool matchCase{false};
    bool wholeWord{false};
};

// Where query occurs in text, in order, at most `limit`: each match starts there and is
// query.size() long. None for an empty query.
[[nodiscard]] std::vector<qsizetype> matchesIn(const QString &text, const QString &query,
                                               SearchOptions options = {}, int limit = 10000);

struct SearchHit {
    QString path;
    qsizetype position{0};
    int line{0};
    QString preview;         // the line around the match, cut at words ("…" where cut)
    qsizetype matchStart{0}; // where the match is in the preview
    int onLine{1};           // the matches on its line it stands for (listed one per line)
};
// Matches of query in the texts, at most `limit`: those in the file `first` (the one being
// edited) first, then the others by path. One per line (counting those it stands for), or
// every one (for replacing).
[[nodiscard]] std::vector<SearchHit> search(const std::map<QString, QString> &texts,
                                            const QString &query, int limit = 200,
                                            const QString &first = {}, SearchOptions options = {},
                                            bool everyMatch = false);
// How many matches of query each text has (only those with some).
[[nodiscard]] std::map<QString, int> matchCounts(const std::map<QString, QString> &texts,
                                                 const QString &query, SearchOptions options = {});

// The replacement as it goes in place of `match` when letter case is not matched: in capitals
// for a match in capitals ("HITTING"), with a capital first letter for a capitalised one
// ("Hitting", a heading's first word), in lowercase for a lowercase one ("designer-prover")
// unless it has capitals past its first letter ("LaTeX", kept), else as typed.
[[nodiscard]] QString caseLike(const QString &match, const QString &replacement);

// The edits that replace the matches of query starting at positions with replacement, last
// first (so that each leaves the earlier positions as they were); unless matchCase, each takes
// its match's case (caseLike). A position where query no longer matches (the text changed since
// it was found) is left alone.
[[nodiscard]] std::vector<TextEdit>
replacementEdits(const QString &text, std::vector<qsizetype> positions, const QString &query,
                 const QString &replacement, SearchOptions options = {});

} // namespace typstuff::text
