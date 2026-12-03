.pragma library
.import "SlideText.js" as SlideText
.import "RevealPlaces.js" as RevealPlaces
.import "RevealPauses.js" as RevealPauses

// "Reveal from step N" on a bullet or paragraph of a slide: the step it shows from, and the one
// edit that changes it. An #uncover or #only around it, in markup (`#uncover("2-")[...]`) or in
// code (`uncover("2-", bullet[...])`, `uncover("2-")[...]`), has its step changed, or, cleared,
// goes. In a slide revealed by #pause lines, its own items move by those (RevealPauses.js).
// Anything else is wrapped where it is, in the syntax valid there: `#uncover("N-")[...]` around a
// paragraph, after a list item's marker (`- #uncover("N-")[...]`), `uncover("N-", ...)` around
// an argument in code (RevealPlaces.js). Positions are UTF-16 offsets into the text.

// A call of uncover or only in the slide, in markup or code, at the match m:
// {start, end, paren, spec, body: [from, to], hash, trailing}, or null when it is not one.
function callAt(t, m) {
    const before = t[m.index - 1]
    if (before === "." || before === "-" || t.slice(SlideText.lineStart(t, m.index), m.index).indexOf("//") >= 0)
        return null
    const hash = before === "#"
    const open = m.index + m[0].length - 1
    const close = SlideText.closing(t, open)
    if (close < 0)
        return null
    const start = hash ? m.index - 1 : m.index
    if (t[close] === "[") {
        const end = SlideText.closing(t, close)
        return end < 0 ? null : { start: start, end: end, paren: open, spec: [open + 1, close - 1],
                                  body: [close + 1, end - 1], hash: hash, trailing: true }
    }
    const args = RevealPlaces.argumentsOf(t, { open: open, close: close })
    return args.length < 2 ? null : { start: start, end: close, paren: open, spec: [args[0].from, args[0].to],
                                      body: [args[1].from, args[1].to], hash: hash, trailing: false }
}

// The innermost uncover or only of the slide around position.
function wrapperAt(t, slide, position) {
    const pattern = /\b(uncover|only)\(/g
    pattern.lastIndex = slide.start
    let found = null
    for (let m = pattern.exec(t); m && m.index < slide.end; m = pattern.exec(t)) {
        const w = callAt(t, m)
        if (w && w.start <= position && position <= w.end)
            found = w
    }
    return found
}

// Whether the wrapper w wraps the unit (an argument in code inside its body) alone: no call
// between them has another argument of content. A caption in `uncover("2-", portrait("a.png",
// [Caption]))` is revealed by that uncover; a bullet of `only("2-", stack([A], [B]))` is one of
// several, revealed on its own.
function wrapsAlone(t, slide, w, unit, position) {
    const between = RevealPlaces.framesAt(t, slide.start, position)
                    .filter(f => f.code && !f.hash && t[f.open] === "(" && f.open > w.paren && f.open <= unit.frame)
    return between.every(f => RevealPlaces.argumentsOf(t, f).filter(a => RevealPlaces.contentArgument(t.slice(a.from, a.to))).length <= 1)
}

// What is at position to reveal: {wrapper, unit, pauses}. The nearest wrapper around it counts
// unless the unit is an argument in code inside it that is one of several (wrapsAlone).
function placeAt(t, slide, position) {
    const w = wrapperAt(t, slide, position)
    const unit = RevealPlaces.unitAt(t, slide, position)
    const inner = w && unit && unit.code && unit.frame !== w.paren && unit.from >= w.body[0] && unit.to <= w.body[1]
                  && !wrapsAlone(t, slide, w, unit, position)
    return { wrapper: inner ? null : w, unit: unit, pauses: RevealPauses.pausesOf(t, slide) }
}

// The steps the slide has now: the last its #pause lines and its uncover and only calls (in
// markup or code: every number of their steps, "2-7" has 7) reach.
function stepsIn(t, slide) {
    let most = Math.max(1, ...SlideText.steps(t, slide).map(s => s.number))
    const pattern = /\b(uncover|only)\(/g
    pattern.lastIndex = slide.start
    for (let m = pattern.exec(t); m && m.index < slide.end; m = pattern.exec(t)) {
        const w = callAt(t, m)
        for (const n of w ? t.slice(w.spec[0], w.spec[1]).match(/\d+/g) || [] : [])
            most = Math.max(most, parseInt(n))
    }
    return most
}

// What is typed in the field, checked: {step} (NaN for nothing: always shown), or {error} that
// says why not. A step goes at most one past the slide's last (a new step at its end): 99 typed
// for 2 would write 97 #pause lines, or a run of empty pages.
function checkStep(t, slide, typed) {
    const s = String(typed).trim()
    if (s === "")
        return { step: NaN }
    if (!/^\d+$/.test(s) || parseInt(s) < 1)
        return { error: "Type a step's number (1, 2, …), or nothing for always" }
    const most = stepsIn(t, slide) + 1
    if (parseInt(s) > most)
        return { error: "At most " + most + ": the slide has " + (most - 1) + (most === 2 ? " step" : " steps") + ", and " + most + " adds one at its end" }
    return { step: parseInt(s) }
}

// The step the thing at position shows from ("" when always), whether there is something there
// to reveal, and by what ("uncover", "pause" or "").
function stepAt(t, slide, position) {
    const p = placeAt(t, slide, position)
    if (p.wrapper)
        return { step: String(SlideText.firstStep(t.slice(p.wrapper.spec[0], p.wrapper.spec[1]))), possible: true, by: "uncover" }
    const step = p.unit ? RevealPauses.stepOf(p.pauses, p.unit.from) : 1
    return { step: step > 1 ? String(step) : "", possible: p.unit !== null, by: step > 1 ? "pause" : "" }
}

// The wrapper w taken away: its body as it reads where w was, with where that body starts.
function unwrapped(t, w) {
    const body = t.slice(w.body[0], w.body[1])
    if (w.trailing)
        return w.hash ? { text: body, at: 0 } : { text: "[" + body + "]", at: 1 }
    if (!w.hash)
        return { text: body, at: 0 }
    return body[0] === "[" ? { text: body.slice(1, -1), at: -1 } : { text: "#" + body, at: 1 }
}

// The edit of the wrapper w for step n (cleared: NaN), the cursor (at position) on its text.
function wrapperEdit(t, w, position, n) {
    if (!(n >= 1)) {
        const u = unwrapped(t, w)
        const inBody = Math.max(0, Math.min(position - w.body[0], w.body[1] - w.body[0]))
        const cursor = Math.max(w.start, Math.min(w.start + u.at + inBody, w.start + u.text.length))
        return { from: w.start, to: w.end, text: u.text, cursor: cursor }
    }
    const spec = "\"" + n + "-\""
    const shift = position >= w.spec[1] ? spec.length - (w.spec[1] - w.spec[0]) : 0
    return t.slice(w.spec[0], w.spec[1]) === spec ? null
         : { from: w.spec[0], to: w.spec[1], text: spec, cursor: position + shift }
}

// The unit wrapped to show from step n: around its argument in code, after its marker for a
// list item, around its line or (on lines of their own) its lines for a paragraph.
function wrapEdit(t, unit, position, n) {
    if (unit.code) {
        const call = "uncover(\"" + n + "-\", "
        return { from: unit.from, to: unit.to, text: call + t.slice(unit.from, unit.to) + ")", cursor: position + call.length }
    }
    const open = "#uncover(\"" + n + "-\")["
    const lead = unit.item ? /^[ \t]*([-+]|\d+\.)[ \t]+/ : /^[ \t]*/
    const head = lead.exec(t.slice(unit.from, unit.to))[0]
    const inner = t.slice(unit.from + head.length, unit.to)
    if (inner.indexOf("\n") < 0)
        return { from: unit.from + head.length, to: unit.to, text: open + inner + "]", cursor: position + open.length }
    const text = head + open + "\n" + t.slice(unit.from, unit.to) + "\n" + head + "]"
    return { from: unit.from, to: unit.to, text: text, cursor: position + head.length + open.length + 1 }
}

// The edit revealing what is at position from step (a number; anything else: always shown), or
// null when nothing changes.
function reveal(t, slide, position, step) {
    const n = parseInt(step)
    const p = placeAt(t, slide, position)
    if (p.wrapper)
        return wrapperEdit(t, p.wrapper, position, n)
    if (!p.unit)
        return null
    const now = RevealPauses.stepOf(p.pauses, p.unit.from)
    if (p.unit.top && p.pauses.length > 0)
        return RevealPauses.edit(t, p.unit, position, now, n >= 1 ? n : 1)
    return n > now ? wrapEdit(t, p.unit, position, n) : null
}
