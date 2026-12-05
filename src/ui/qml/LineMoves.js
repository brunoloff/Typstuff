.pragma library

// Alt+Up and Alt+Down: lines moved past their neighbours, as text, apart from the editor.
// A whole paragraph (blank lines, or the text's ends, on both sides) moving across a blank line
// trades places with the whole paragraph beyond it, the blank lines staying between the two:
// paragraphs never merge; never with a paragraph holding a call's own line (`#slide(...)[`),
// which it passes a line at a time. Part of a paragraph moves a line at a time. On the pages the block is
// the cursor's whole paragraph (or list item), and it stays in the call or block it is in: a
// line that opens or closes one (`#slide(...)[`, `]`) neither moves nor is passed there.
// language: the file's ("typst", "latex"), Typst's unless another is given. LaTeX's items are
// `\item` lines, its blocks its braces and environments (`\begin{…}` opens one, `\end{…}`
// closes it), its comments `%`, its steps `\pause`.

function blank(line) { return line.trim() === "" }
function item(line, language = "typst") {
    return language === "latex" ? /^\s*\\item\b/.test(line) : /^\s*([-+]|\d+\.)\s/.test(line)
}
// How many more brackets (LaTeX: braces and environments) the line opens than it closes,
// strings and comments left out.
function depth(line, language = "typst") {
    if (language === "latex") {
        const code = line.replace(/\\[%{}]/g, "").replace(/%.*$/, "")
        let d = (code.match(/\\begin\s*\{/g) || []).length - (code.match(/\\end\s*\{/g) || []).length
        for (const c of code)
            d += c === "{" ? 1 : c === "}" ? -1 : 0
        return d
    }
    const code = line.replace(/"(\\.|[^"\\])*"/g, "").replace(/\/\/.*$/, "")
    let d = 0
    for (const c of code)
        d += "([{".indexOf(c) >= 0 ? 1 : ")]}".indexOf(c) >= 0 ? -1 : 0
    return d
}
// LaTeX's heading lines, which stand alone as items do.
const latexHeading = /^\s*\\(part|chapter|(sub)*section|(sub)?paragraph)\*?\s*[\[{]/
function bounds(line, language = "typst") {
    return blank(line) || item(line, language) || depth(line, language) !== 0
           || (language === "latex" && latexHeading.test(line))
}
// What ends a paragraph above or below it: a blank line; in LaTeX also a heading's or an
// environment's line (`\section{…}`, `\begin{…}` right above a paragraph).
function separates(line, language) {
    return blank(line) || (language === "latex" && !item(line, language) && bounds(line, language))
}
function balanced(lines, r, language = "typst") {
    let d = 0
    for (let k = r[0]; k <= r[1]; ++k) d += depth(lines[k], language)
    return d === 0
}

// The lines [i, j] the selection (from, to) covers, as indexes into lines.
function covered(lines, from, to) {
    let i = -1, j = -1
    for (let k = 0, at = 0; k < lines.length; at += lines[k].length + 1, ++k) {
        const end = at + lines[k].length
        if (i < 0 && from <= end) i = k
        if (to <= end) { j = k; break }
    }
    return [i, j < 0 ? lines.length - 1 : j]
}

// On the pages: the paragraph around line i (a run of lines that are not blank), unless it is a
// list item, which moves alone.
function paragraphOf(lines, i, language = "typst") {
    if (bounds(lines[i], language))
        return [i, i]
    let a = i, b = i
    while (a > 0 && !bounds(lines[a - 1], language)) --a
    while (b < lines.length - 1 && !bounds(lines[b + 1], language)) ++b
    return [a, b]
}

// A list revealed by #pause lines (`- One` `#pause` `- Two`): a list item moving trades places
// with the next item past the #pause lines (and blank lines) between them, which stay where they
// are. The steps stay in place and the items go through them in their new order, as a #pause
// list reads: moving the #pause line instead would show two items at one step.
const pauseLine = /^[ \t]*#pause[ \t]*$/
const latexPause = /^[ \t]*\\pause[ \t]*$/
function pastPauses(lines, i, j, direction, language = "typst") {
    const near = direction > 0 ? j + 1 : i - 1
    const pause = language === "latex" ? latexPause : pauseLine
    if (!item(lines[i], language) || !pause.test(lines[near]))
        return null
    let g = near
    while (g >= 0 && g < lines.length && (pause.test(lines[g]) || blank(lines[g])))
        g += direction
    const alone = k => k + 1 >= lines.length || bounds(lines[k + 1], language) || pause.test(lines[k + 1])
    if (g < 0 || g >= lines.length || !item(lines[g], language) || !alone(g) || !alone(j))
        return null // an item of more than a line, or no item there: a line at a time
    return { gap: direction > 0 ? [near, g - 1] : [g + 1, near], other: [g, g] }
}

// The lines the block [i, j] trades places with, going direction (-1 up, 1 down): the next line;
// or, past blank lines, the paragraph there, with those blank lines as the gap; or, past #pause
// lines, the next item (pastPauses). Null at an end.
function neighbour(lines, i, j, direction, language = "typst") {
    const near = direction > 0 ? j + 1 : i - 1
    if (near < 0 || near >= lines.length)
        return null
    const paused = pastPauses(lines, i, j, direction, language)
    if (paused)
        return paused
    const inside = k => k >= 0 && k < lines.length
    let text = false
    for (let k = i; k <= j; ++k) text = text || !blank(lines[k])
    const whole = (i === 0 || separates(lines[i - 1], language)) && (j === lines.length - 1 || separates(lines[j + 1], language))
    if (!text || !whole || !blank(lines[near]))
        return { gap: [], other: [near, near] }
    let g = near
    while (inside(g) && blank(lines[g])) g += direction
    if (!inside(g))
        return { gap: [], other: [near, near] }
    let far = g
    while (inside(far + direction) && !blank(lines[far + direction])) far += direction
    const other = direction > 0 ? [g, far] : [far, g]
    for (let k = other[0]; k <= other[1]; ++k)
        if (depth(lines[k], language) !== 0) // a call's or block's own line (`#slide(...)[`): a line at a time
            return { gap: [], other: [near, near], structure: true }
    const gap = direction > 0 ? [near, g - 1] : [g + 1, near]
    return { gap: gap, other: other }
}

// The edit moving the selection's lines (from, to: the selection) one step: { from, to, text }
// to replace and shift, how far the selection moves; null when nothing can move.
function move(text, from, to, direction, paragraph, language = "typst") {
    const lines = text.split("\n")
    if (to > from && text[to - 1] === "\n")
        --to // a selection to a line's start leaves that line
    let [i, j] = covered(lines, from, to)
    if (paragraph && i === j)
        [i, j] = paragraphOf(lines, i, language)
    const n = neighbour(lines, i, j, direction, language)
    if (!n || paragraph && (n.structure || !(balanced(lines, [i, j], language) && balanced(lines, n.other, language))))
        return null // on the pages, out of a slide or a block: not a move but a break
    const part = r => r.length === 0 ? [] : lines.slice(r[0], r[1] + 1)
    const block = lines.slice(i, j + 1)
    const passed = direction > 0 ? part(n.other).concat(part(n.gap)) : part(n.gap).concat(part(n.other))
    const first = Math.min(i, n.other[0]), last = Math.max(j, n.other[1])
    const start = lines.slice(0, first).reduce((s, l) => s + l.length + 1, 0)
    const old = lines.slice(first, last + 1).join("\n")
    const moved = direction > 0 ? part(n.other).concat(part(n.gap), block) : block.concat(part(n.gap), part(n.other))
    const shift = passed.reduce((s, l) => s + l.length + 1, 0)
    return { from: start, to: start + old.length, text: moved.join("\n"), shift: direction * shift }
}
