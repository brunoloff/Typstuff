.pragma library
.import "BeamerText.js" as BeamerText

// The dock's "Reveal from step" on a beamer frame (RevealEdits.js does Typst's): what the thing
// at the cursor shows from, and the edit making it show from another step. An `\item` gets an
// overlay specification (`\item<3->`), an `\uncover`, `\only`, `\visible` or `\onslide` around
// the cursor has its specification changed (taken away, the command goes and its text stays),
// and anything else on a line is wrapped in `\uncover<n->{…}`. Positions are UTF-16.

// The overlay command with a group around position: {start, specStart, specEnd, open, end}
// (open: its "{", end: after its "}"), the innermost; null for none.
function wrapperAt(t, slide, position) {
    const pattern = /\\(uncover|only|visible|onslide)\s*<([^>\n]*)>\s*\{/g
    pattern.lastIndex = slide.start
    let found = null
    for (let m = pattern.exec(t); m && m.index < slide.end; m = pattern.exec(t)) {
        const open = m.index + m[0].length - 1
        const end = BeamerText.groupEnd(t, open)
        if (end > 0 && m.index <= position && position < end) {
            const specStart = t.indexOf("<", m.index) + 1
            found = { start: m.index, specStart: specStart, specEnd: specStart + m[2].length, open: open, end: end }
        }
    }
    return found
}

// The line around position: {from, to} (its text without the indent), and its \item's
// specification when it is an item: {item: {at (after \item), spec: [start, end] or null}}.
function lineAt(t, position) {
    const from = BeamerText.lineStart(t, position)
    const end = t.indexOf("\n", position)
    const to = end < 0 ? t.length : end
    const indent = /^[ \t]*/.exec(t.slice(from, to))[0].length
    const item = /^\\item(?![A-Za-z@])(<[^>\n]*>)?/.exec(t.slice(from + indent, to))
    const at = from + indent + "\\item".length
    return { from: from + indent, to: to, item: item ? { at: at, spec: item[1] ? [at + 1, at + item[1].length - 1] : null } : null }
}

// Whether position is on the frame's own lines (\begin{frame}, \end{frame}, \frametitle).
function ownLine(t, slide, position) {
    const line = t.slice(BeamerText.lineStart(t, position), t.indexOf("\n", position) < 0 ? t.length : t.indexOf("\n", position))
    return /\\(begin|end)\s*\{frame\}|\\frametitle|^\s*$/.test(line) || position < slide.start || position > slide.end
}

// The step the thing at position shows from ("" when always), whether there is something to
// reveal there, and by what ("uncover", "item", "pause" or ""), as RevealEdits.stepAt's.
function stepAt(t, slide, position) {
    const wrapper = wrapperAt(t, slide, position)
    if (wrapper)
        return { step: String(BeamerText.firstStep(t.slice(wrapper.specStart, wrapper.specEnd), 1)), possible: true, by: "uncover" }
    const line = lineAt(t, position)
    if (line.item && line.item.spec)
        return { step: String(BeamerText.firstStep(t.slice(line.item.spec[0], line.item.spec[1]), 1)), possible: true, by: "item" }
    const pauses = BeamerText.steps(t, slide).filter(s => s.kind === "pause" && s.position < position).length
    return { step: pauses > 0 ? String(pauses + 1) : "", possible: !ownLine(t, slide, position), by: pauses > 0 ? "pause" : "" }
}

// The highest step a frame's overlays name.
function stepsIn(t, slide) {
    return Math.max(1, ...BeamerText.steps(t, slide).map(s => s.number))
}

// A typed step: {step} (NaN: always), or {error}, as RevealEdits.checkStep's.
function checkStep(t, slide, typed) {
    const s = String(typed).trim()
    if (s === "")
        return { step: NaN }
    if (!/^\d+$/.test(s) || parseInt(s) < 1)
        return { error: "Type a step's number (1, 2, …), or nothing for always" }
    const most = stepsIn(t, slide) + 1
    if (parseInt(s) > most)
        return { error: "At most " + most + ": the frame has " + (most - 1) + (most === 2 ? " step" : " steps") + ", and " + most + " adds one at its end" }
    return { step: parseInt(s) }
}

// The edit showing the thing at position from step n (NaN: always), {from, to, text, cursor},
// or null when nothing changes.
function reveal(t, slide, position, n) {
    const always = !(n >= 1)
    const wrapper = wrapperAt(t, slide, position)
    if (wrapper && always) { // the command goes, its text stays
        const body = t.slice(wrapper.open + 1, wrapper.end - 1)
        return { from: wrapper.start, to: wrapper.end, text: body, cursor: Math.max(wrapper.start, position - (wrapper.open + 1 - wrapper.start)) }
    }
    if (wrapper)
        return { from: wrapper.specStart, to: wrapper.specEnd, text: n + "-", cursor: position + (String(n).length + 1) - (wrapper.specEnd - wrapper.specStart) }
    const line = lineAt(t, position)
    if (line.item) {
        const spec = line.item.spec ? [line.item.spec[0] - 1, line.item.spec[1] + 1] : [line.item.at, line.item.at]
        const text = always ? "" : "<" + n + "->"
        return { from: spec[0], to: spec[1], text: text, cursor: position + text.length - (spec[1] - spec[0]) }
    }
    if (always || ownLine(t, slide, position) || line.from >= line.to)
        return null
    const open = "\\uncover<" + n + "->{"
    return { from: line.from, to: line.to, text: open + t.slice(line.from, line.to) + "}", cursor: position + open.length }
}
