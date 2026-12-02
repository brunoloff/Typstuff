.pragma library
.import "SlideText.js" as SlideText
.import "LineMoves.js" as LineMoves

// "Reveal from step N" on a bullet or paragraph of a slide: what is there to reveal at a position
// (an #uncover or #only around it, else its list item or paragraph), and the one edit that
// writes `#uncover("N-")[...]` around it, changes the step of the one there, or, cleared, takes
// that one away. Positions are UTF-16 offsets into the text.

// The innermost #uncover(...)[...] or #only(...)[...] of the slide around position:
// {start, end, spec: [from, to] (inside its parentheses), body: [from, to] (inside its brackets)}.
function wrapperAt(t, slide, position) {
    const pattern = /#(uncover|only)\(/g
    pattern.lastIndex = slide.start
    let found = null
    for (let m = pattern.exec(t); m && m.index < slide.end; m = pattern.exec(t)) {
        const open = m.index + m[0].length - 1
        const close = SlideText.closing(t, open)
        const end = close > 0 && t[close] === "[" ? SlideText.closing(t, close) : -1
        if (end > 0 && m.index <= position && position <= end)
            found = { start: m.index, end: end, spec: [open + 1, close - 1], body: [close + 1, end - 1] }
    }
    return found
}

// Lines that end a paragraph for this: blank lines, list items, headings, lines of code (#pause)
// and lines that open or close a bracket (the slide's own).
function bound(line) {
    return LineMoves.blank(line) || LineMoves.item(line) || LineMoves.depth(line) !== 0 || /^\s*[=#]/.test(line)
}

// The lines to wrap at position, [from, to] (from the first line's start to the last one's end):
// its list item, or its paragraph; null on a blank line or on the slide's own lines.
function unitAt(t, slide, position) {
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
    return from > slide.start && to < slide.end ? [from, to] : null
}

// The step the thing at position is revealed from ("" when it is always shown), and whether
// there is something there to reveal.
function stepAt(t, slide, position) {
    const w = wrapperAt(t, slide, position)
    if (w)
        return { step: String(SlideText.firstStep(t.slice(w.spec[0], w.spec[1]))), possible: true }
    return { step: "", possible: unitAt(t, slide, position) !== null }
}

// The edit revealing what is at position from step (a number; anything else: always shown), or
// null when nothing changes.
function reveal(t, slide, position, step) {
    const n = parseInt(step)
    const spec = "\"" + n + "-\""
    const w = wrapperAt(t, slide, position)
    if (w && !(n >= 1)) {
        const inside = t.slice(w.body[0], w.body[1])
        const cursor = Math.max(w.start, Math.min(position - (w.body[0] - w.start), w.start + inside.length))
        return { from: w.start, to: w.end, text: inside, cursor: cursor }
    }
    if (w) {
        const shift = position >= w.spec[1] ? spec.length - (w.spec[1] - w.spec[0]) : 0
        return t.slice(w.spec[0], w.spec[1]) === spec ? null
             : { from: w.spec[0], to: w.spec[1], text: spec, cursor: position + shift }
    }
    const unit = n >= 1 ? unitAt(t, slide, position) : null
    if (!unit)
        return null
    const open = "#uncover(" + spec + ")["
    const indent = /^[ \t]*/.exec(t.slice(unit[0], unit[1]))[0]
    const inner = t.slice(unit[0] + indent.length, unit[1])
    if (inner.indexOf("\n") < 0)
        return { from: unit[0] + indent.length, to: unit[1], text: open + inner + "]", cursor: position + open.length }
    const text = indent + open + "\n" + t.slice(unit[0], unit[1]) + "\n" + indent + "]"
    return { from: unit[0], to: unit[1], text: text, cursor: position + indent.length + open.length + 1 }
}
