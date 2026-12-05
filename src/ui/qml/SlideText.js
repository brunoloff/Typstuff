.pragma library
.import "BeamerText.js" as BeamerText

// A deck's slides, read from its source: slides made by a call at the start of a line (#slide,
// #title-slide, #focus-slide... as typslides, polylux and touying name them), or, in a touying
// deck that has none, its "=" and "==" headings, each slide running to the next; and the steps in
// a slide (#pause, #uncover, #only). A slide is {start, end, name, heading}: start is its line's
// start, end just after its last bracket. Positions are UTF-16 offsets into the text.

const closers = { "(": ")", "[": "]", "{": "}" }
// Statements embedded in markup run to the end of their line (with what their brackets hold).
const keywords = ["let", "set", "show", "import", "include", "if", "for", "while", "return", "context"]
const namePattern = /[A-Za-z_][\w-]*(?:\.[A-Za-z_][\w-]*)*/y
const slidePattern = /#([\w-]*slide)[(\[]/y
const headingPattern = /[ \t]*(={1,2})[ \t]/y

function stringEnd(t, i) {
    for (let k = i + 1; k < t.length; ++k) {
        if (t[k] === "\\")
            ++k
        else if (t[k] === t[i])
            return k + 1
    }
    return -1
}
function rawEnd(t, i) {
    let n = 0
    while (t[i + n] === "`")
        ++n
    if (n === 2)
        return i + 2 // `` is empty raw text
    const close = t.indexOf("`".repeat(n), i + n)
    return close < 0 ? -1 : close + n
}

// The index after what starts at i when it is read as a whole, its brackets not counted (a
// comment, a string in code, raw text, math, an escaped character), else i; -1 when unclosed.
function skipped(t, i, code) {
    const c = t[i], next = t[i + 1]
    if (c === "/" && next === "/" && (code || t[i - 1] !== ":")) { // not a link's "https://"
        const end = t.indexOf("\n", i)
        return end < 0 ? t.length : end
    }
    if (c === "/" && next === "*") {
        const end = t.indexOf("*/", i + 2)
        return end < 0 ? -1 : end + 2
    }
    if (c === "\"" && code || c === "$")
        return stringEnd(t, i)
    if (c === "`")
        return rawEnd(t, i)
    if (c === "\\" && !code)
        return Math.min(t.length, i + 2)
    return i
}

// The index after the bracket that closes the one at open: code in ( and {, markup in [;
// -1 when it is not closed.
function closing(t, open) {
    const closer = closers[t[open]]
    const code = t[open] !== "["
    let i = open + 1
    while (i >= 0 && i < t.length) {
        const s = skipped(t, i, code)
        if (s !== i)
            i = s
        else if (t[i] === closer)
            return i + 1
        else if (code ? t[i] in closers : t[i] === "[")
            i = closing(t, i)
        else if (!code && t[i] === "#")
            i = embedded(t, i + 1)
        else
            ++i
    }
    return -1
}

// A statement's end: its line's end, past what its brackets hold.
function statementEnd(t, i) {
    while (i >= 0 && i < t.length && t[i] !== "\n") {
        const s = skipped(t, i, true)
        i = s !== i ? s : t[i] in closers ? closing(t, i) : i + 1
    }
    return i
}

// The index after the expression a "#" embeds in markup, starting at i (after the "#"): a group,
// a statement, or a name with the brackets of its calls; -1 when a bracket is not closed.
function embedded(t, i) {
    if (t[i] in closers)
        return closing(t, i)
    namePattern.lastIndex = i
    const name = namePattern.exec(t)
    if (!name)
        return i
    let k = i + name[0].length
    if (keywords.indexOf(name[0]) >= 0)
        return statementEnd(t, k)
    while (k >= 0 && (t[k] === "(" || t[k] === "["))
        k = closing(t, k)
    return k
}

function lineStart(t, i) { return t.lastIndexOf("\n", i - 1) + 1 }
function atLineStart(t, i) { return t.slice(lineStart(t, i), i).trim() === "" }

// The text's slides made by calls, and its "=" and "==" headings, at the top level, in order.
function marks(t) {
    const calls = [], headings = []
    let i = 0
    while (i >= 0 && i < t.length) {
        if (i === 0 || t[i - 1] === "\n") {
            headingPattern.lastIndex = i
            const heading = headingPattern.exec(t)
            if (heading)
                headings.push(i)
        }
        const s = skipped(t, i, false)
        if (s !== i) {
            i = s
            continue
        }
        if (t[i] !== "#") {
            i = t[i] === "[" ? closing(t, i) : i + 1
            continue
        }
        const end = embedded(t, i + 1)
        slidePattern.lastIndex = i
        const call = slidePattern.exec(t)
        if (call && end > i && atLineStart(t, i))
            calls.push({ start: lineStart(t, i), end: end, name: call[1], heading: false })
        i = end > i ? end : i + 1
    }
    return { calls: calls, headings: headings }
}

// A touying deck's heading slides: each to the next heading, its trailing blank lines left out.
function headingSlides(t, starts) {
    return starts.map((start, k) => {
        const next = k + 1 < starts.length ? starts[k + 1] : t.length
        return { start: start, end: start + t.slice(start, next).replace(/\s+$/, "").length, name: "heading", heading: true }
    })
}

// The slides of a text, in order. A text with no slide call nor touying deck has none: found
// at once, without reading it character by character (a long document is not a deck). language:
// the file's; a LaTeX file's are its beamer frames (BeamerText.js).
function slides(t, language = "typst") {
    if (language === "latex")
        return BeamerText.slides(t)
    const touying = /#import\s+"@preview\/touying:/.test(t)
    if (!touying && !/#[\w-]*slide[(\[]/.test(t))
        return []
    const found = marks(t)
    if (found.calls.length > 0 || !touying)
        return found.calls
    return headingSlides(t, found.headings)
}

// The index of the slide a position is in (from its line's start to its last bracket), or -1.
function slideAt(list, position) {
    return list.findIndex(s => s.start <= position && position <= s.end)
}

// The first step a specification of uncover or only names ("2-", 2, "2-4", (1, 3)): its first
// number, 1 for one that starts open ("-3").
function firstStep(spec) {
    const number = /\d+/.exec(spec)
    return /^\s*"?\s*-/.test(spec) || !number ? 1 : parseInt(number[0])
}

// The steps of a slide, in order: {position (its "#", or its name called in code, as an
// argument of #grid), number, kind ("pause", "uncover", "only"), shown (where what it reveals
// starts)}. A pause starts the step after the pauses before it; uncover and only start at the
// first step they name.
function steps(t, slide, language = "typst") {
    if (language === "latex")
        return BeamerText.steps(t, slide)
    const out = []
    const pattern = /#(pause)\b|(#|[^\w.#-])(uncover|only)\(/g
    pattern.lastIndex = slide.start
    let pauses = 0
    for (let m = pattern.exec(t); m && m.index < slide.end; m = pattern.exec(t)) {
        const position = m[2] && m[2] !== "#" ? m.index + 1 : m.index
        if (t.slice(lineStart(t, position), position).indexOf("//") >= 0)
            continue // in a comment
        if (m[1]) {
            const after = /\S/g
            after.lastIndex = m.index + m[0].length
            const shown = after.exec(t)
            out.push({ position: position, number: ++pauses + 1, kind: "pause", shown: shown ? shown.index : position })
        } else {
            const open = m.index + m[0].length - 1
            const close = closing(t, open)
            const spec = close < 0 ? "" : t.slice(open + 1, close - 1)
            out.push({ position: position, number: firstStep(spec), kind: m[3], shown: close < 0 ? position : close + 1 })
        }
    }
    return out
}

// Whether position is in a slide with steps (where a footnote is numbered again on each step).
function animatedAt(t, position, language = "typst") {
    const list = slides(t, language)
    const i = slideAt(list, position)
    return i >= 0 && steps(t, list[i], language).length > 0
}

// The steps' markers of a page or pages ([{page, x, y, number}], y in points): those on one page
// less than `near` points apart in height made one, so that they do not cover each other. Each
// has its steps' numbers (in order, once each) and a label: "3", "2,4", or "2–5" for more.
function mergedMarks(places, near) {
    const sorted = places.slice().sort((a, b) => a.page - b.page || a.y - b.y)
    const out = []
    for (const p of sorted) {
        const last = out[out.length - 1]
        if (last && last.page === p.page && p.y - last.y < near) {
            if (last.numbers.indexOf(p.number) < 0)
                last.numbers.push(p.number)
            continue
        }
        out.push({ page: p.page, x: p.x, y: p.y, number: p.number, numbers: [p.number] })
    }
    for (const m of out) {
        const n = m.numbers.sort((a, b) => a - b)
        m.label = n.length === 1 ? String(n[0]) : n.length === 2 ? n.join(",") : n[0] + "–" + n[n.length - 1]
    }
    return out
}
