.pragma library

// Brackets and quotes typed in pairs in the source, as code editors do: an opener types its
// closer too, the cursor between; typing that closer right before it steps over it; Backspace
// right after the opener takes both; with a selection the opener and closer go around it. Not
// before a word (an opener there starts something that goes round the word) nor, for the quotes
// and $, right after one or after a backslash (an escape).

const closerOf = { "(": ")", "[": "]", "{": "}", "\"": "\"", "$": "$" }

function wordChar(c) {
    return c !== undefined && c !== "" && (c.toLowerCase() !== c.toUpperCase() || /[0-9_]/.test(c))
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

// What typing ch does with the selection [start, end) of text: an edit {from, to, text, cursor,
// selectFrom, selectTo} (selectFrom and selectTo only when it selects), or null for the usual
// typing.
function typed(text, start, end, ch) {
    const closer = closerOf[ch]
    if (start !== end)
        return closer === undefined ? null
             : { from: start, to: end, text: ch + text.substring(start, end) + closer,
                 cursor: end + 1, selectFrom: start + 1, selectTo: end + 1 }
    const next = text[start]
    const previous = text[start - 1]
    const symmetric = ch === "\"" || ch === "$"
    if (next === ch && ")]}\"$".indexOf(ch) >= 0 && (!symmetric || closesOnLine(text, start, ch)))
        return { from: start, to: start, text: "", cursor: start + 1 }
    if (closer === undefined || wordChar(next) || previous === "\\")
        return null
    if (symmetric && (wordChar(previous) || closesOnLine(text, start, ch)))
        return null
    return { from: start, to: start, text: ch + closer, cursor: start + 1 }
}

// Backspace at `at` (no selection) right between an opener and its closer: both go
// ({from, to}); null otherwise.
function backspaced(text, at) {
    const closer = closerOf[text[at - 1]]
    return closer !== undefined && text[at] === closer ? { from: at - 1, to: at + 1 } : null
}
