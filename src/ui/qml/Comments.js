.pragma library

// Ctrl+/: the cursor's line, or the selected lines, commented out with the language's marker
// (Typst's `// ` unless another is given) or, when every line with text is commented already,
// uncommented, as text, apart from the editor. The marks go at
// the lines' least indentation, so that the block keeps its shape; blank lines are left alone.

function blank(line) { return line.trim() === "" }
function indentOf(line) { return /^[ \t]*/.exec(line)[0].length }

// The lines the selection (from, to) covers: [start, end) in the text. A selection ending at a
// line's start leaves that line out.
function linesOf(text, from, to) {
    const last = to > from && text[to - 1] === "\n" ? to - 1 : to
    const start = text.lastIndexOf("\n", from - 1) + 1
    const end = text.indexOf("\n", last)
    return { start: start, end: end < 0 ? text.length : end }
}

// A marker as a regular expression's text.
function escaped(marker) { return marker.replace(/[.*+?^${}()|[\]\\\/]/g, "\\$&") }

// The edit ({from, to, text}) and how far a position on the first line moves (shift), or null
// when the lines are all blank.
function toggle(text, from, to, marker = "//") {
    const span = linesOf(text, from, to)
    const lines = text.substring(span.start, span.end).split("\n")
    const filled = lines.filter(l => !blank(l))
    if (filled.length === 0)
        return null
    const mark = escaped(marker)
    const commented = filled.every(l => new RegExp("^[ \\t]*" + mark).test(l))
    const indent = Math.min(...filled.map(indentOf))
    const changed = lines.map(l => blank(l) ? l
                              : commented ? l.replace(new RegExp("^([ \\t]*)" + mark + " ?"), "$1")
                              : l.slice(0, indent) + marker + " " + l.slice(indent))
    const first = blank(lines[0]) ? 0 : changed[0].length - lines[0].length
    return { from: span.start, to: span.end, text: changed.join("\n"), shift: first }
}
