.pragma library
.import "LineMoves.js" as LineMoves
.import "SlideEdits.js" as SlideEdits

// Alt+Up and Alt+Down (and the outline's Move section up / down, and its drag) on a heading's
// line: the whole section moves, from its heading to the line before the next heading of the
// same or a higher level, past the neighbouring section of the same level. It never leaves its
// parent section: next to a heading of a higher level it does not move. The blank lines after
// each section stay where they were, so the text's spacing between sections is kept. language:
// the file's ("typst", "latex"), Typst's unless another is given.

// LaTeX's headings, from \part (1) to \subparagraph (7), starting a line; the lines that end
// the last section (the document's end, the appendix, the bibliography) are -1: no section runs
// past them, and they move with none.
const latexHeadings = ["part", "chapter", "section", "subsection", "subsubsection", "paragraph", "subparagraph"]
const latexEnds = /^[ \t]*\\(end\{document\}|appendix\b|bibliography\{|printbibliography\b|begin\{thebibliography\})/
function latexLevels(lines) {
    let verbatim = false
    return lines.map(line => {
        const heading = verbatim ? null : /^[ \t]*\\([a-z]+)\*?[ \t]*[\[{]/.exec(line)
        const ends = !verbatim && latexEnds.test(line)
        if (/\\(begin|end)\{(verbatim|lstlisting|minted|comment)\*?\}/.test(line))
            verbatim = /\\begin\{/.test(line) && !/\\end\{/.test(line)
        return ends ? -1 : heading ? latexHeadings.indexOf(heading[1]) + 1 : 0
    })
}

// The heading level of every line (0: not a heading); lines in raw blocks (```) and in math
// that runs over several lines (`$ a` / `= b $`) are no headings; in LaTeX, lines in verbatim
// environments.
function levels(lines, language = "typst") {
    if (language === "latex")
        return latexLevels(lines)
    let raw = false, math = false
    return lines.map(line => {
        const level = raw || math ? 0 : (/^[ \t]*(=+)[ \t]/.exec(line) || ["", ""])[1].length
        if (/^[ \t]*```/.test(line))
            raw = !raw
        else if (!raw && (line.replace(/\\\$/g, "").match(/\$/g) || []).length % 2 === 1)
            math = !math
        return level
    })
}

// Whether lines [a, b] hold whole calls and blocks: a section in a slide's `#slide[ ... ]`
// runs out of it, and is left to the line rules.
function nested(lines, a, b, language = "typst") {
    let d = 0
    for (let k = a; k <= b && d >= 0; ++k) d += LineMoves.depth(lines[k], language)
    return d === 0
}

// The section headed at line i: [i, last line before the next heading of level <= its own].
function sectionFrom(lines, marks, i) {
    let e = i + 1
    while (e < lines.length && (marks[e] === 0 || marks[e] > marks[i])) ++e
    return [i, e - 1]
}

// The section whose heading the selection (from, to) is on: {lines, marks, range}, or null when
// the selection is not on a single heading line (or the section is no whole block of text).
function at(text, from, to, language = "typst") {
    const lines = text.split("\n")
    const [i, j] = LineMoves.covered(lines, from, to)
    const marks = levels(lines, language)
    if (i !== j || marks[i] <= 0)
        return null
    const range = sectionFrom(lines, marks, i)
    return nested(lines, range[0], range[1], language) ? { lines: lines, marks: marks, range: range } : null
}

// The neighbouring section of the same level going direction, or null (the text's end, or a
// heading of a higher level: the parent's end or start).
function sibling(s, direction) {
    const level = s.marks[s.range[0]]
    if (direction > 0) {
        const k = s.range[1] + 1
        return k < s.lines.length && s.marks[k] === level ? sectionFrom(s.lines, s.marks, k) : null
    }
    let k = s.range[0] - 1
    while (k >= 0 && (s.marks[k] === 0 || s.marks[k] > level)) --k
    return k >= 0 && s.marks[k] === level ? sectionFrom(s.lines, s.marks, k) : null
}

// A section's lines without the blank lines that end it.
function body(lines, r) {
    let b = r[1]
    while (b > r[0] && LineMoves.blank(lines[b])) --b
    return [r[0], b]
}

// The edit moving the section the selection is on past its neighbour going direction:
// {from, to, text, shift} as LineMoves.move gives it; null when it cannot move.
function move(text, from, to, direction, language = "typst") {
    const s = at(text, from, to, language)
    const other = s ? sibling(s, direction) : null
    if (!other || !nested(s.lines, other[0], other[1], language))
        return null
    const [upper, lower] = direction > 0 ? [s.range, other] : [other, s.range]
    const lines = s.lines
    const slice = r => lines.slice(r[0], r[1] + 1)
    const a = body(lines, upper), b = body(lines, lower)
    const gapA = lines.slice(a[1] + 1, upper[1] + 1), gapB = lines.slice(b[1] + 1, lower[1] + 1)
    const moved = slice(b).concat(gapA, slice(a), gapB)
    const start = lines.slice(0, upper[0]).reduce((n, l) => n + l.length + 1, 0)
    const old = lines.slice(upper[0], lower[1] + 1).join("\n")
    const size = r => slice(r).reduce((n, l) => n + l.length + 1, 0)
    const passed = (direction > 0 ? size(b) : size(a)) + gapA.reduce((n, l) => n + l.length + 1, 0)
    return { from: start, to: start + old.length, text: moved.join("\n"), shift: direction * passed }
}

// The outline's drag: the section headed at position moved, a sibling at a time, to before the
// first sibling heading at or after target (after the last sibling when none is), as one edit:
// {from, to, text, shift}, shift being how far its heading moved; null when it stays.
function moveBefore(text, position, target, language = "typst") {
    let now = text, at0 = position
    for (let step = 0; step < 1000; ++step) {
        const s = at(now, at0, at0, language)
        const down = s ? sibling(s, 1) : null, up = s ? sibling(s, -1) : null
        const startOf = r => s.lines.slice(0, r[0]).reduce((n, l) => n + l.length + 1, 0)
        const direction = down && startOf(down) < target ? 1 : up && startOf(up) >= target ? -1 : 0
        const edit = direction !== 0 ? move(now, at0, at0, direction, language) : null
        if (!edit)
            break
        now = now.slice(0, edit.from) + edit.text + now.slice(edit.to)
        at0 += edit.shift
    }
    if (now === text)
        return null
    const edit = SlideEdits.difference(text, now, 0)
    return { from: edit.from, to: edit.to, text: edit.text, shift: at0 - position }
}
