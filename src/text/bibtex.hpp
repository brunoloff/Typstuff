#pragma once

#include <QString>

#include <vector>

namespace peertype::text {

// An entry of a BibTeX file, for the citation card's search: its key and the fields shown.
struct BibEntry {
    QString key;
    QString type; // "article", "book", ...
    QString title;
    QString author;
    QString year;
    // Where it appeared, when given (a new entry's form asks for those its type has).
    QString journal{};
    QString booktitle{};
    QString publisher{};
    QString pages{};
    bool operator==(const BibEntry &) const = default;
};

// The entries of a BibTeX text, in order. Field values lose their outer braces or quotes and
// their inner braces; @string, @preamble and @comment are skipped, and so is anything that is
// not an entry. A reading for searching, not a full BibTeX parser.
[[nodiscard]] std::vector<BibEntry> bibEntries(const QString &text);

// Whether a key can be a BibTeX key that Typst can cite: as a label's name (letters, digits,
// `_`, `-`, `.` and `:`), which leaves out spaces, commas and braces.
[[nodiscard]] bool isBibKey(const QString &key);

// An entry written as BibTeX: `@type{key,` then the author, title, journal, booktitle,
// publisher, pages and year that are not empty,
// one per line, each value in braces (braces of its own dropped, so that it stays one value),
// then `}` and a newline. The type is lowercased; "misc" when empty.
[[nodiscard]] QString bibtexOf(const BibEntry &entry);

// How an entry reads beside its key in completions: the first author's surname (both, for two
// authors; "et al." after the first for more) and the year, "Levin et al. 2009"; each surname
// the part before a comma ("Levin, David A."), else the last word ("David A. Levin"). Empty when
// the entry has neither author nor year.
[[nodiscard]] QString citationReading(const QString &author, const QString &year);

} // namespace peertype::text
