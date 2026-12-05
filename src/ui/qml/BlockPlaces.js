.pragma library
.import "LineMoves.js" as LineMoves

// Where an insert that is a block of its own (a theorem, a proof, a table, a figure, a new
// slide) goes, so that it never splits a heading or a paragraph: at the cursor on an empty
// line, in place of a selection (which becomes its content), and on a line with text after the
// cursor's paragraph (on a heading, after the heading's line); the blank lines around it are
// the editor's (insertBlock). A line that opens or closes a call or block (`#theorem[...` over
// lines, `]`) has no paragraph to go after: there the block goes at the cursor. A numbered
// equation goes at the cursor (inlinePlace).

// A heading's line: Typst's `= …`, LaTeX's \section{…} and its kin.
function heading(line) {
    return /^[ \t]*=+[ \t]/.test(line) || /^[ \t]*\\(part|chapter|(sub)*section|(sub)?paragraph)\*?[ \t]*[\[{]/.test(line)
}

// The position the block goes at, for the selection (from, to) in text.
// language: the file's (LineMoves.js).
function place(text, from, to, language = "typst") {
    if (to > from)
        return from
    const lines = text.split("\n")
    let i = LineMoves.covered(lines, from, from)[0]
    if (LineMoves.blank(lines[i]) || LineMoves.depth(lines[i], language) !== 0)
        return from
    if (!heading(lines[i]))
        while (i + 1 < lines.length && !LineMoves.blank(lines[i + 1]) && !heading(lines[i + 1])
               && LineMoves.depth(lines[i + 1], language) === 0)
            ++i
    return lines.slice(0, i + 1).reduce((n, l) => n + l.length + 1, 0) - 1
}

// A numbered equation is often part of a sentence ("we have $ x = y $ <eq:1> and so"): it goes
// at the cursor, not after the paragraph, at a word's end rather than inside it, with a space
// on a side where a word would touch it (none before a full stop): {from, to, before, after} to
// replace and add round it. Null where it goes as a block: on an empty line or a heading's.
function inlinePlace(text, from, to) {
    const lines = text.split("\n")
    const line = lines[LineMoves.covered(lines, from, from)[0]]
    if (LineMoves.blank(line) || heading(line))
        return null
    const word = c => /[\wÀ-￿]/.test(c ?? "")
    if (to === from)
        while (word(text[from - 1]) && word(text[from]))
            to = ++from
    return { from: from, to: to, before: word(text[from - 1]) ? " " : "", after: word(text[to]) ? " " : "" }
}
