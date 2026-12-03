#pragma once

#include <QString>
#include <QStringList>
#include <QStringView>

#include <functional>
#include <vector>

namespace peertype::text {

// A stretch of a text, [start, end) in UTF-16.
struct Span {
    qsizetype start{0};
    qsizetype end{0};
    bool operator==(const Span &) const = default;
};

// The words worth checking in a text's prose (the spans Typst's markup has as plain text):
// runs of letters, apostrophes inside them included ("don't"). Left out, as names or code
// rather than words: single letters, words in capitals (acronyms), mixed case inside a word
// ("PeerType"), and the letters of a token with digits, underscores or what an address or a
// path has (`://`, `@`, `/`, a dot between letters).
[[nodiscard]] std::vector<Span> proseWords(QStringView text, const std::vector<Span> &prose);

// Those of proseWords that `correct` does not accept.
[[nodiscard]] std::vector<Span> misspelt(QStringView text, const std::vector<Span> &prose,
                                         const std::function<bool(QStringView)> &correct);

// The language a Typst text sets for its text, from its first `set text(lang: "de")` (with
// `region: "at"`, or as `lang: "de-at"`: "de_AT"); "" when it sets none.
[[nodiscard]] QString documentLanguage(QStringView text);

// Whether a dictionary (its name: "en_US", "en_US-large") is one of the language a text sets
// ("en_GB" needs en_GB, "en" any English); a text that sets none takes any.
[[nodiscard]] bool dictionaryCovers(const QString &language, const QString &dictionary);

// The Hunspell dictionary for a language in the first of `folders` that has one: the path of
// its .aff and .dic files without the extension. "de_AT" is looked for as it is, then as "de"
// (de.aff, de_DE.aff, else the first de_*.aff by name; English's usual one is en_US); "" when
// there is none.
[[nodiscard]] QString findDictionary(const QString &language, const QStringList &folders);

// The words of a word list (one per line, blank lines left out), and the list with one more
// (unchanged when it has it already).
[[nodiscard]] QStringList readWordList(const QString &file);
bool addToWordList(const QString &file, const QString &word);

} // namespace peertype::text
