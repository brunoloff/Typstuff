.pragma library

// Brackets and quotes typed in pairs in the source, as code editors do: an opener types its
// closer too, the cursor between; typing that closer right before it steps over it (only a closer
// put in so, still on its line: one already in the text is typed as usual, so that a stray `$`
// on the line never makes a typed one vanish); Backspace right after the opener takes both; with
// a selection the opener and closer go around it. Only before a space, a closer or punctuation
// (pairsBefore), nor, for the quotes and $, right after a word or an open one, nor after a
// backslash (an escape).

// A language's brackets typed in pairs, each opener then its closer (Language::bracketPairs);
// Typst's unless another is given. A backslash and the character after it are one opener or
// closer (LaTeX's "\(" and "\)"): typed after a backslash, the opener's closer comes too.
const typstPairs = "()[]{}\"\"$$"
function units(pairs) {
    const out = []
    for (let i = 0; i < pairs.length; ++i)
        out.push(pairs[i] === "\\" && i + 1 < pairs.length ? pairs[i] + pairs[++i] : pairs[i])
    return out
}
function closerOf(pairs, opener) {
    const all = units(pairs)
    for (let i = 0; i + 1 < all.length; i += 2)
        if (all[i] === opener)
            return all[i + 1]
    return undefined
}

function wordChar(c) {
    return c !== undefined && c !== "" && (c.toLowerCase() !== c.toUpperCase() || /[0-9_]/.test(c))
}

// Whether an opener ch typed before next types its closer too: at a line's end, before a space,
// a closer or punctuation, as editors do (before a word it starts something that goes round
// the word; a quote or $ before another starts nothing: "$" before "$y$" is typed as it is).
function pairsBefore(next, ch) {
    if (next === undefined || /\s/.test(next))
        return true
    return ")]}.,;:>$\"".indexOf(next) >= 0 && next !== ch
}

// Whether ch, a quote or $, typed at `at` closes one opened earlier on the line: an odd number of
// them before it (not counting escaped ones).
function closesOnLine(text, at, ch) {
    const lineStart = text.lastIndexOf("\n", at - 1) + 1
    let count = 0
    for (let i = lineStart; i < at; ++i)
        if (text[i] === ch && text[i - 1] !== "\\")
            ++count
    return count % 2 === 1
}

// The closers put in by typing their openers, each {ch, tail}: the closer and the rest of its
// line after it, which typing before it leaves as it is. Where one is now (on the line of
// `at`), or -1 when it is gone or the line changed after it.
function closerPlace(text, at, closer) {
    const lineEnd = text.indexOf("\n", at) < 0 ? text.length : text.indexOf("\n", at)
    const place = lineEnd - closer.tail.length - 1
    return place >= at && text[place] === closer.ch && text.slice(place + 1, lineEnd) === closer.tail ? place : -1
}
// Those still in place for the cursor at `at`.
function liveClosers(text, at, closers) { return (closers || []).filter(c => closerPlace(text, at, c) >= 0) }

// What typing ch does with the selection [start, end) of text, given the closers put in so far
// (liveClosers): an edit {from, to, text, cursor, selectFrom, selectTo, closer} (selectFrom and
// selectTo only when it selects; closer, {ch, tail}, when it puts one in; stepped, the closer
// stepped over), or null for the usual typing.
function typed(text, start, end, ch, closers, pairs = typstPairs) {
    const closer = closerOf(pairs, ch)
    const lineEnd = text.indexOf("\n", end) < 0 ? text.length : text.indexOf("\n", end)
    if (start !== end) {
        if (closer === undefined)
            return null
        const oneLine = text.substring(start, end).indexOf("\n") < 0
        return { from: start, to: end, text: ch + text.substring(start, end) + closer, cursor: end + 1,
                 selectFrom: start + 1, selectTo: end + 1,
                 closer: oneLine ? { ch: closer, tail: text.slice(end, lineEnd) } : undefined }
    }
    const next = text[start]
    const previous = text[start - 1]
    const symmetric = closer === ch
    const own = (closers || []).find(c => c.ch === ch && closerPlace(text, start, c) === start)
    if (next === ch && own !== undefined)
        return { from: start, to: start, text: "", cursor: start + 1, stepped: own }
    // After a backslash (not an escaped one): an escaped pair's opener, "\(".
    const escaped = previous === "\\" && text[start - 2] !== "\\" ? closerOf(pairs, "\\" + ch) : undefined
    if (escaped !== undefined && pairsBefore(next, ch))
        return { from: start, to: start, text: ch + escaped, cursor: start + 1 }
    if (closer === undefined || !pairsBefore(next, ch) || previous === "\\")
        return null
    if (symmetric && (wordChar(previous) || closesOnLine(text, start, ch)))
        return null
    return { from: start, to: start, text: ch + closer, cursor: start + 1, closer: { ch: closer, tail: text.slice(start, lineEnd) } }
}

// Backspace at `at` (no selection) right between an opener and its closer: both go
// ({from, to}); null otherwise.
function backspaced(text, at, pairs = typstPairs) {
    const escaped = closerOf(pairs, text.slice(at - 2, at))
    if (text[at - 2] === "\\" && escaped !== undefined && text.slice(at, at + escaped.length) === escaped)
        return { from: at - 2, to: at + escaped.length }
    const closer = closerOf(pairs, text[at - 1])
    return closer !== undefined && text[at] === closer ? { from: at - 1, to: at + 1 } : null
}

// Backspace on the pages at `at` (no selection), where brackets show nothing: right after
// closing brackets (`#only(5)[probe]|`) what shows before the cursor goes, inside them ("e"),
// never a closer alone, which would leave the call unclosed; after an empty pair, or a formula's
// or a call's end inside them, the cursor only steps in. Right inside an empty pair both go, as
// in the source. {from, to, cursor} (from === to: nothing goes); null with no bracket there.
function pageBackspaced(text, at) {
    let inside = at
    while (text[inside - 1] === "]" && text[inside - 2] !== "\\")
        --inside
    const empty = text[inside - 1] === "[" && text[inside] === "]"
    if (inside === at)
        return empty ? { from: at - 1, to: at + 1, cursor: at - 1 } : null
    const shown = !empty && inside > 0 && "$)}\n".indexOf(text[inside - 1]) < 0
    return shown ? { from: inside - 1, to: inside, cursor: inside - 1 } : { from: inside, to: inside, cursor: inside }
}
