.pragma library
.import "RevealPlaces.js" as RevealPlaces

// A slide revealed with #pause lines (`- One` `#pause` `- Two`): what shows at a step is what
// comes before that many pauses, so an item's step is one more than the pauses before it in the
// slide's own body. Its step changes by the #pause lines right above it: a later step adds
// some, an earlier one takes some away, and what follows it moves with it, as pauses go. This
// is the edit that leaves no trace at the steps before (the slide hides what follows a pause in
// a block of its own); an #uncover around a list item leaves its bullet showing.

const pauseLine = /^[ \t]*#pause[ \t]*$/

// The starts of the #pause lines in the slide's own body, in order.
function pausesOf(t, slide) {
    const out = []
    const lines = t.slice(slide.start, slide.end).split("\n")
    for (let k = 0, at = slide.start; k < lines.length; at += lines[k].length + 1, ++k)
        if (pauseLine.test(lines[k]) && RevealPlaces.topLevel(RevealPlaces.framesAt(t, slide.start, at), slide))
            out.push(at)
    return out
}

// The step what starts at position shows from: one more than the pauses before it.
function stepOf(pauses, position) { return 1 + pauses.filter(p => p < position).length }

// The lines right above the line starting at `from` that are blank or #pause, as
// {start, lines: [the lines' texts]}.
function runAbove(t, from) {
    const lines = []
    let start = from
    while (start > 0) {
        const lineStart = t.lastIndexOf("\n", start - 2) + 1
        const line = t.slice(lineStart, start - 1)
        if (line.trim() !== "" && !pauseLine.test(line))
            break
        lines.unshift(line)
        start = lineStart
    }
    return { start: start, lines: lines }
}

// The edit taking the unit (a top-level item or paragraph, starting at its line's start) at
// step `from` to step `to` (1 for always shown) by the pauses above it, the cursor (at
// position) on the same text; null when nothing changes (none to take away for an earlier one).
function edit(t, unit, position, from, to) {
    const indent = /^[ \t]*/.exec(t.slice(unit.from, unit.to))[0]
    if (to > from) {
        const text = (indent + "#pause\n").repeat(to - from)
        return { from: unit.from, to: unit.from, text: text, cursor: position + text.length }
    }
    const run = runAbove(t, unit.from)
    let fewer = from - to
    for (let k = run.lines.length - 1; k >= 0 && fewer > 0; --k) {
        if (pauseLine.test(run.lines[k])) {
            run.lines.splice(k, 1)
            --fewer
        }
    }
    if (fewer === from - to)
        return null
    const text = run.lines.map(l => l + "\n").join("")
    return { from: run.start, to: unit.from, text: text, cursor: position - (unit.from - run.start - text.length) }
}
