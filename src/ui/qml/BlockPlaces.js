.pragma library
.import "LineMoves.js" as LineMoves

// Where an insert that is a block of its own (a theorem, a proof, a numbered equation, a table,
// a figure) goes, so that it never splits a heading or a paragraph: at the cursor on an empty
// line, in place of a selection (which becomes its content), and on a line with text after the
// cursor's paragraph (on a heading, after the heading's line); the blank lines around it are
// the editor's (insertBlock). A line that opens or closes a call or block (`#theorem[...` over
// lines, `]`) has no paragraph to go after: there the block goes at the cursor.

function heading(line) { return /^[ \t]*=+[ \t]/.test(line) }

// The position the block goes at, for the selection (from, to) in text.
function place(text, from, to) {
    if (to > from)
        return from
    const lines = text.split("\n")
    let i = LineMoves.covered(lines, from, from)[0]
    if (LineMoves.blank(lines[i]) || LineMoves.depth(lines[i]) !== 0)
        return from
    if (!heading(lines[i]))
        while (i + 1 < lines.length && !LineMoves.blank(lines[i + 1]) && !heading(lines[i + 1])
               && LineMoves.depth(lines[i + 1]) === 0)
            ++i
    return lines.slice(0, i + 1).reduce((n, l) => n + l.length + 1, 0) - 1
}
