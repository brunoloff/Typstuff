#pragma once

#include <QString>
#include <QVariantList>
#include <QVariantMap>

#include <utility>
#include <vector>

namespace peertype::typst {

// What a UTF-16 position of a Typst text is in, for the preview's cards: the calls around it
// (innermost first) with their arguments and the parameters of Typst's functions, a reference,
// the heading, figure or equation there and its label, and code that makes the text. The shape
// is pt_inspect's in peertype_typst.h; an empty map for a position outside the text.
[[nodiscard]] QVariantMap inspectAt(const QString &text, qsizetype position);
// The calls in markup that draw nothing (#v, #h, #pagebreak, #colbreak).
[[nodiscard]] QVariantList spacersOf(const QString &text);
// The text's set rules, in order.
[[nodiscard]] QVariantList setRulesOf(const QString &text);
// The link a position is strictly inside, in the text as it is (pt_inspect_link's shape):
// {start, end, targetStart, targetEnd, bodyStart, bodyEnd, hasBody}, or an empty map.
[[nodiscard]] QVariantMap linkIn(const QString &text, qsizetype position);
// The text's prose, for spell checking: [start, end) UTF-16 ranges of its markup's words, in
// order (not code, math, raw text, labels, references, links or comments).
[[nodiscard]] std::vector<std::pair<qsizetype, qsizetype>> proseOf(const QString &text);

} // namespace peertype::typst
