.pragma library

// List items as Enter continues them (SourceText.listEnter): Typst's markers ("- ", "+ ",
// "1. ") and LaTeX's "\item" (with a description's "[term]").

// The item a line starts, or null: {indent, marker, length (of the indent, marker and the space
// after it)}. language: the file's id ("typst", "latex").
function itemOf(line, language) {
    const found = language === "latex"
        ? /^([ \t]*)(\\item(?:\[[^\]\n]*\])?)(?![A-Za-z@])[ \t]*/.exec(line)
        : /^(\s*)([-+]|\d+\.)\s+/.exec(line)
    return found ? { indent: found[1], marker: found[2], length: found[0].length } : null
}

// The marker of the item after one: the next number; LaTeX's "\item" (a description's term
// left to write).
function next(marker, language) {
    if (language === "latex")
        return "\\item"
    return /^\d+\.$/.test(marker) ? (parseInt(marker) + 1) + "." : marker
}

// The characters that, typed right after the marker Enter put, replace it: a marker typed out
// of habit ("- ", a heading's "= ", LaTeX's "\item"), a call's closing bracket.
function typedOver(language) {
    return language === "latex" ? "\\" : "-+=/*0123456789])}"
}

// Whether a line is an item with nothing in it yet.
function empty(line, item) {
    return line.trim() === (item.indent + item.marker).trim()
}

// Enter on an empty LaTeX item whose list's \end is on the next line: the item goes and the
// cursor goes past the \end, on a line of its own (the list ends). {from, to, text (the edit),
// cursor}, or null when no \end comes next.
function leaving(text, lineStart, lineEnd) {
    const next = /^\n[ \t]*\\end\{[^}\n]*\}[^\n]*/.exec(text.slice(lineEnd))
    if (!next)
        return null
    const past = lineEnd + next[0].length
    return { from: lineStart, to: past, text: text.substring(lineEnd + 1, past) + "\n",
             cursor: lineStart + past - lineEnd }
}
