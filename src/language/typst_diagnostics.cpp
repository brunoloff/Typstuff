// Typst's diagnostics as the editor shows them (TypstLanguage::explained).
#include "language/typst_language.hpp"

#include "text/stray_dollar.hpp"
#include "text/unknown_names.hpp"

namespace typstuff::language {
namespace {

bool unclosed(const document::Diagnostic &d) {
    return d.message.startsWith(QStringLiteral("unclosed delimiter"));
}

// An unclosed bracket makes everything after it in its file read wrongly: the errors there are
// its consequences (a "#figure(" being typed gave 92), so after the first unclosed delimiter of
// a file only it is kept.
std::vector<document::Diagnostic> withoutCascades(const std::vector<document::Diagnostic> &all) {
    std::map<QString, qsizetype> unclosedAt;
    for (const document::Diagnostic &d : all)
        if (d.error && unclosed(d))
            if (const auto it = unclosedAt.find(d.path);
                it == unclosedAt.end() || d.start < it->second)
                unclosedAt[d.path] = d.start;
    std::vector<document::Diagnostic> kept;
    for (const document::Diagnostic &d : all) {
        const auto it = unclosedAt.find(d.path);
        if (it == unclosedAt.end() || d.start <= it->second)
            kept.push_back(d);
    }
    return kept;
}

// An unclosed `$` that Typst finds far from the slip (a stray `$` earlier, which took the next
// formula's `$` as its closer): the diagnostic moved to the stray one, saying where Typst saw it.
document::Diagnostic atStrayDollar(document::Diagnostic d, const QString &text) {
    if (!unclosed(d) || d.start >= text.size() || text[d.start] != QLatin1Char('$'))
        return d;
    const std::optional<qsizetype> stray = text::strayDollar(text, d.start);
    if (!stray)
        return d;
    const auto line = text.left(d.start).count(QLatin1Char('\n')) + 1;
    const QString seen = QStringLiteral("Typst finds a $ unclosed at line %1: this one, alone in "
                                        "its paragraph, took the next formula's $ as its closer.")
                             .arg(line);
    d.hints = d.hints.isEmpty() ? seen : d.hints + QLatin1Char('\n') + seen;
    d.start = *stray;
    d.end = *stray + 1;
    return d;
}

// A name Typst does not know that another file defines: how to bring it in.
document::Diagnostic withNameHint(document::Diagnostic d, const std::map<QString, QString> &texts) {
    const QString elsewhere = text::unknownNameHint(texts, d.path, d.message);
    if (!elsewhere.isEmpty())
        d.hints = d.hints.isEmpty() ? elsewhere : d.hints + QLatin1Char('\n') + elsewhere;
    return d;
}

} // namespace

std::vector<document::Diagnostic>
TypstLanguage::explained(const std::vector<document::Diagnostic> &all,
                         const std::map<QString, QString> &texts) const {
    std::vector<document::Diagnostic> shown;
    for (const document::Diagnostic &d : withoutCascades(all)) {
        const auto text = texts.find(d.path);
        shown.push_back(
            withNameHint(atStrayDollar(d, text == texts.end() ? QString() : text->second), texts));
    }
    return shown;
}

} // namespace typstuff::language
