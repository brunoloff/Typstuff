.pragma library

// The sentence at a place of the source, for Alt+click on the pages: from after the previous
// sentence's end (., ! or ? and a space) or the start of its paragraph or list item, to its own
// end mark, or the end of the paragraph or item; spaces around it left out.

// A line that starts a block: Typst's list markers and headings; LaTeX's \item, a heading, an
// environment's \begin or \end.
const latexBlock = /^\s*\\(item\b|(part|chapter|(sub)*section|(sub)?paragraph)\*?\s*[\[{]|begin\{|end\{)/
// Whether the line starting at i opens a paragraph or a list item (or is blank).
function opensBlock(text, i) {
    const end = text.indexOf("\n", i)
    const line = text.slice(i, end < 0 ? text.length : end)
    return line.trim() === "" || /^\s*([-+]|\d+\.|=+)\s/.test(line) || latexBlock.test(line)
}
// Whether a sentence ends just before position: an end mark, maybe a closing quote or bracket,
// then a space or a line's end.
function endsBefore(text, position) {
    let k = position - 1
    while (k >= 0 && "\"')]*_".includes(text[k]))
        --k
    return k >= 0 && ".!?".includes(text[k]) && (position >= text.length || /\s/.test(text[position]))
}

function bounds(text, position) {
    // Right after an end mark: the sentence it ends.
    let from = endsBefore(text, position) ? position - 1 : position
    while (from > 0 && !endsBefore(text, from)) {
        if (text[from - 1] === "\n" && opensBlock(text, from))
            break
        --from
    }
    let to = position
    while (to < text.length && !endsBefore(text, to)) {
        if (text[to] === "\n" && opensBlock(text, to + 1))
            break
        ++to
    }
    // The list item's or heading's marker is not part of its first sentence (nor LaTeX's \item).
    const marker = /^\s*([-+]|\d+\.|=+|\\item(\[[^\]\n]*\])?)\s+/.exec(text.slice(from, to))
    if (marker && (from === 0 || text[from - 1] === "\n"))
        from += marker[0].length
    while (from < to && /\s/.test(text[from]))
        ++from
    while (to > from && /\s/.test(text[to - 1]))
        --to
    return { from: from, to: to }
}
