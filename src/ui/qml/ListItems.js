.pragma library

// List items as Enter continues them (SourceText.listEnter): Typst's markers ("- ", "+ ",
// "1. ") and LaTeX's "\item" (with a description's "[term]"); and the rows Enter on the pages
// makes in a call's list of items (Typst's) or a table (LaTeX's).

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

// Typst's: Enter on the pages at the end of an item's words, where the item is one argument of
// a call on a line of its own (`uncover("7-", bullet[…]),` in a #stack): a new item like it on
// the next line, empty, the cursor in it. {at, text, cursor}, or null.
function callItem(text, at) {
    const lineEnd = text.indexOf("\n", at) < 0 ? text.length : text.indexOf("\n", at)
    const rest = text.substring(at, lineEnd)
    if (!/^\][\])]*,\s*$/.test(rest))
        return null
    let open = at - 1
    for (let depth = 0; open >= 0 && text[open] !== "\n"; --open) {
        if (text[open] === "]")
            ++depth
        else if (text[open] === "[" && depth-- === 0)
            break
    }
    const lineStart = text.lastIndexOf("\n", at - 1) + 1
    const head = text.substring(lineStart, open + 1)
    if (open < lineStart || !/^\s*#?[\w.-]+[(\[]/.test(head))
        return null
    return { at: lineEnd, text: "\n" + head + rest.replace(/\s+$/, ""), cursor: lineEnd + 1 + head.length }
}

// The innermost LaTeX environment open at a position (from the \begin and \end before it), or
// "".
function environmentAt(text, at) {
    const open = []
    const marks = /\\(begin|end)\{([^}\n]*)\}/g
    for (let m = marks.exec(text); m !== null && m.index < at; m = marks.exec(text)) {
        if (m[1] === "begin")
            open.push(m[2])
        else
            open.pop()
    }
    return open.length > 0 ? open[open.length - 1] : ""
}

// LaTeX's: Enter on the pages in a table (tabular and its kin) ends the row, ` \\` and a new
// line. {at, text, cursor}, or null outside tables.
function tableRow(text, at) {
    if (!/^(tabular\*?|tabularx|tabulary|longtable\*?)$/.test(environmentAt(text, at)))
        return null
    return { at: at, text: " \\\\\n", cursor: at + 4 }
}
