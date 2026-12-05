// LatexLanguage::explained: TeX's diagnostics as the editor shows them (CP-19).

#include "language/latex_language.hpp"
#include "latex/latex_syntax.hpp"

namespace typstuff::language {
namespace {

// The last $ (or $$) left open at or before a position of a text, from the syntax tree's
// colours (an unclosed math's opener is an error); none when there is none.
std::optional<document::Highlight> openDollarBefore(const QString &text, qsizetype position) {
    std::optional<document::Highlight> found;
    for (const document::Highlight &h : latex::highlight(text))
        if (h.start <= position && h.tag == document::HighlightTag::Error &&
            text.at(h.start) == QLatin1Char('$') && (!found || h.start > found->start))
            found = h;
    return found;
}

// TeX's "Missing $ inserted" where a $ was left open (a blank line ended its paragraph, or it
// took the next formula's $ as its closer): placed at that $, with what to do.
document::Diagnostic atStrayDollar(document::Diagnostic d,
                                   const std::map<QString, QString> &texts) {
    const auto text = texts.find(d.path);
    if (!d.error || text == texts.end() ||
        !d.message.contains(QStringLiteral("Missing $ inserted")))
        return d;
    const std::optional<document::Highlight> open = openDollarBefore(text->second, d.start);
    if (!open)
        return d;
    d.start = open->start;
    d.end = open->end;
    const QString hint = QStringLiteral(
        "This $ opens math that is not closed before its paragraph ends: close it with another "
        "$, or type \\$ for a dollar sign.");
    d.hints = d.hints.isEmpty() ? hint : hint + QLatin1Char('\n') + d.hints;
    return d;
}

} // namespace

std::vector<document::Diagnostic>
LatexLanguage::explained(const std::vector<document::Diagnostic> &all,
                         const std::map<QString, QString> &texts) const {
    std::vector<document::Diagnostic> out;
    out.reserve(all.size());
    for (const document::Diagnostic &d : all)
        out.push_back(atStrayDollar(d, texts));
    return out;
}

} // namespace typstuff::language
