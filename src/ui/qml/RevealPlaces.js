.pragma library
.import "SlideText.js" as SlideText
.import "LineMoves.js" as LineMoves

// What "Reveal from step" wraps at a position of a slide: the brackets around it (each read as
// markup or code, as Typst reads them), and in the innermost one where there is one, the thing
// to wrap: in markup its list item or paragraph, in code (a call's arguments, as
// `#stack(...)`'s) its argument. Positions are UTF-16 offsets into the text.

const closers = { "(": ")", "[": "]", "{": "}" }
// Statements whose code is not content to reveal (a `#let`'s value, a `#set` rule).
const statement = /^#(let|set|show|import|include|return)\b/

// The bracket a frame opens at i, read in markup (code false) or code: whether it is one there.
function opensAt(t, i, code) { return code ? t[i] in closers : t[i] === "[" }

// The brackets around position, outermost first, read from `from` (a line's start, in markup):
// {open, close, code, hash}: open the index of its "(", "[" or "{" (or, hash, of the "#" of an
// expression embedded in markup, the whole of which is code), close the index after its end.
function framesAt(t, from, position) {
    const out = []
    let i = from, code = false
    while (i >= 0 && i < position) {
        const s = SlideText.skipped(t, i, code)
        if (s !== i) {
            i = s
            continue
        }
        const opens = opensAt(t, i, code)
        if (!opens && (code || t[i] !== "#")) {
            ++i
            continue
        }
        const end = opens ? SlideText.closing(t, i) : SlideText.embedded(t, i + 1)
        if (end >= 0 && end <= position) {
            i = end > i ? end : i + 1
            continue
        }
        code = opens ? t[i] !== "[" : true
        out.push({ open: i, close: end < 0 ? t.length : end, code: code, hash: !opens })
        ++i
    }
    return out
}

// The arguments in a code frame "(...)": [{from, to}] trimmed, split at its top-level commas.
function argumentsOf(t, frame) {
    const out = []
    const last = frame.close - 1
    let start = frame.open + 1, i = start
    const push = () => {
        const text = t.slice(start, i)
        const lead = /^\s*/.exec(text)[0].length
        if (text.trim() !== "")
            out.push({ from: start + lead, to: start + lead + text.trim().length })
    }
    while (i >= 0 && i < last) {
        const s = SlideText.skipped(t, i, true)
        if (s !== i)
            i = s < 0 ? last : s
        else if (t[i] in closers)
            i = Math.min(last, Math.max(i + 1, SlideText.closing(t, i)))
        else if (t[i] === ",") {
            push()
            start = ++i
        } else
            ++i
    }
    push()
    return out
}

// Whether an argument is content to reveal: a content block or a call, not a named one
// (`spacing: 1em`), a number or a string.
function contentArgument(text) { return text[0] === "[" || /^[A-Za-z_][\w.-]*\s*[(\[]/.test(text) }

// Lines that end a paragraph: blank lines, list items, lines of code (#pause, #set) and lines
// that open or close a bracket.
function bound(line) {
    return LineMoves.blank(line) || LineMoves.item(line) || LineMoves.depth(line) !== 0 || /^\s*[=#]/.test(line)
}

// In a markup frame (a heading's slide: {open: its start, close: its end + 1}), the lines
// [from, to] to wrap at position: its list item, or its paragraph, all inside the frame's
// brackets; null on a blank line or a line of code or brackets.
function markupUnit(t, frame, position) {
    const lines = t.split("\n")
    const i = LineMoves.covered(lines, position, position)[0]
    if (LineMoves.blank(lines[i]) || LineMoves.depth(lines[i]) !== 0 || /^\s*[=#]/.test(lines[i]))
        return null
    let a = i, b = i
    if (!LineMoves.item(lines[i])) {
        while (a > 0 && !bound(lines[a - 1])) --a
        while (b < lines.length - 1 && !bound(lines[b + 1])) ++b
    }
    const from = lines.slice(0, a).reduce((s, l) => s + l.length + 1, 0)
    const to = from + lines.slice(a, b + 1).join("\n").length
    if (from <= frame.open || to >= frame.close - 1)
        return null
    return { from: from, to: to, code: false, item: a === b && LineMoves.item(lines[a]) }
}

// Whether the frames hold position in the slide's own body (not in a call or block in it): its
// #pause lines are there. A heading's slide has no brackets of its own.
function topLevel(frames, slide) {
    return slide.heading ? frames.length === 0 : frames.length === 2 && frames[0].hash && !frames[1].code
}

// The thing to wrap at position in the slide: {from, to, code, item, frame (its code frame's
// open), top}, or null. The innermost frame with one decides: markup gives its item or paragraph,
// a call's arguments the argument (a block inline with its call is that argument); never in a
// statement, a code block, or the slide's own call.
function unitAt(t, slide, position) {
    const frames = framesAt(t, slide.start, position)
    const first = slide.heading ? 0 : 2
    if (frames.length < first)
        return null
    for (let k = frames.length - 1; k >= first - 1; --k) {
        const f = k >= 0 ? frames[k] : null
        if (f && (f.hash && statement.test(t.slice(f.open, f.open + 8)) || t[f.open] === "{"))
            return null
        if (f && f.hash)
            continue
        const unit = !f || !f.code ? markupUnit(t, f || { open: slide.start, close: slide.end + 1 }, position)
                   : argumentsOf(t, f).find(a => a.from <= position && position <= a.to && contentArgument(t.slice(a.from, a.to)))
        if (unit) {
            unit.code = f ? f.code : false
            unit.frame = f ? f.open : -1
            unit.top = topLevel(frames.slice(0, k + 1), slide)
            return unit
        }
        if (f && !f.code && lineWithin(t, f, position))
            return null // a line of code or brackets in a block of lines: not the block around it
    }
    return null
}

// Whether position's line is all inside the frame's brackets (on lines of their own).
function lineWithin(t, frame, position) {
    const end = t.indexOf("\n", position)
    return SlideText.lineStart(t, position) > frame.open && (end < 0 ? t.length : end) < frame.close - 1
}
