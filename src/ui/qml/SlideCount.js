.pragma library
.import "SlideText.js" as SlideText

// How many pages (steps) a typslides slide makes. typslides counts them from the slide's #pause
// lines and the #uncover and #only at its top level (the highest step each names), unless the
// slide's `subslides:` says how many: a reveal inside another one's body asks for steps it never
// makes. What a slide needs, what its call says, and the one edit of its `subslides:` that shows
// every step (or takes away the pages that only repeat its last step).

// The typslides slides that take `subslides:`.
const counted = ["slide", "blank-slide"]

// Whether the text is a typslides deck (it imports the package).
function typslides(t) { return /#import\s+"@preview\/typslides:/.test(t) }

// The highest step a specification of #uncover or #only names, as typslides reads it ("2-4": 4,
// "3-": 3, "-2": 2, (1, "5-"): 5); 1 at least.
function highestStep(spec) {
    let top = 1
    for (const part of spec.replace(/[()"\s]/g, "").split(",")) {
        const ends = part.split("-")
        const n = parseInt(ends.length > 1 && ends[1] !== "" ? ends[1] : ends[0])
        if (n > top)
            top = n
    }
    return top
}

// The slide's steps (SlideText.steps), each {kind, highest (the step it asks for at most),
// nested (inside another #uncover or #only's body, which typslides does not look into: in its
// parentheses or the content block after them)}.
function reveals(t, slide) {
    const bodies = []
    return SlideText.steps(t, slide).map(step => {
        const nested = bodies.some(b => b[0] < step.position && step.position < b[1])
        if (step.kind === "pause")
            return { kind: step.kind, highest: step.number, nested: nested }
        const open = t.indexOf("(", step.position)
        const close = SlideText.closing(t, open)
        if (close >= 0)
            bodies.push([open, t[close] === "[" ? SlideText.closing(t, close) : close])
        const spec = close < 0 ? null : parts(t, open, close - 1)[0]
        const highest = spec ? highestStep(t.slice(spec[0], spec[1])) : step.number
        return { kind: step.kind, highest: Math.max(highest, step.number), nested: nested }
    })
}

// {highest: the highest step any reveal of the slide asks for, auto: the pages typslides makes
// without `subslides:`}.
function needs(t, slide) {
    const list = reveals(t, slide)
    const top = list.filter(r => !r.nested)
    const auto = Math.max(1, top.filter(r => r.kind === "pause").length + 1,
                          ...top.filter(r => r.kind !== "pause").map(r => r.highest))
    return { highest: Math.max(auto, ...list.map(r => r.highest)), auto: auto }
}

// The top-level parts of a call's arguments between open "(" and close ")": [[from, to]] each
// to its comma (or to close).
function parts(t, open, close) {
    const out = []
    let i = open + 1, from = open + 1
    while (i >= 0 && i < close) {
        const s = SlideText.skipped(t, i, true)
        if (s !== i) {
            i = s
        } else if ("([{".indexOf(t[i]) >= 0) {
            i = SlideText.closing(t, i)
        } else {
            if (t[i] === ",") {
                out.push([from, i])
                from = i + 1
            }
            ++i
        }
    }
    out.push([from, close])
    return out
}

// The slide's call: {body (where its content block starts when it has no parentheses), args:
// {open, close} its parentheses or null, subslides: {index (its part), parts, from, to (its
// value), value} or null}.
function call(t, slide) {
    const at = t.indexOf("#", slide.start) + 1 + slide.name.length
    const end = t[at] === "(" ? SlideText.closing(t, at) : -1
    if (end < 0)
        return { body: at, args: null, subslides: null }
    const list = parts(t, at, end - 1)
    const k = list.findIndex(p => /^\s*subslides\s*:/.test(t.slice(p[0], p[1])))
    if (k < 0)
        return { body: end, args: { open: at, close: end - 1 }, subslides: null }
    const written = /^(\s*subslides\s*:\s*)([\s\S]*?)\s*$/.exec(t.slice(list[k][0], list[k][1]))
    const from = list[k][0] + written[1].length
    return { body: end, args: { open: at, close: end - 1 },
             subslides: { index: k, parts: list, from: from, to: from + written[2].length, value: written[2] } }
}

// What the slide's `subslides:` should become for every step to show and no page more: {count,
// now (its number now, null without one), remove (its steps alone make count)}; null when it is
// right, when the slide's count is not a number, or out of a typslides deck's #slide and
// #blank-slide.
function offer(t, slide) {
    if (slide.heading || counted.indexOf(slide.name) < 0 || !typslides(t))
        return null
    const need = needs(t, slide)
    const written = call(t, slide).subslides
    if (written && written.value !== "auto" && !/^\d+$/.test(written.value))
        return null
    const now = written && written.value !== "auto" ? parseInt(written.value) : null
    if ((now ?? need.auto) < need.highest)
        return { count: need.highest, now: now, remove: false }
    if (now !== null && now > need.highest)
        return { count: need.highest, now: now, remove: need.auto >= need.highest }
    return null
}

function replacing(from, to, text) { return { from: from, to: to, text: text, cursor: from + text.length } }

// The edit (one replacement, {from, to, text, cursor}) that does what offer says: the number
// written in place of the old one, or a named argument added in the call's parentheses (they are
// added when it has only a content block), or `subslides:` taken away with its comma.
function edit(t, slide, wanted) {
    const c = call(t, slide)
    if (wanted.remove)
        return removal(t, c)
    const count = String(wanted.count)
    if (c.subslides)
        return replacing(c.subslides.from, c.subslides.to, count)
    if (!c.args)
        return replacing(c.body, c.body, "(subslides: " + count + ")")
    const inside = t.slice(c.args.open + 1, c.args.close).replace(/\s+$/, "")
    const at = c.args.open + 1 + inside.length
    return replacing(at, at, (inside === "" ? "" : inside.endsWith(",") ? " " : ", ") + "subslides: " + count)
}

function nextText(t, i) { return i + t.slice(i).length - t.slice(i).replace(/^\s+/, "").length }

// `subslides:` taken away: with the comma before it, or the first with the one after it; the
// parentheses too when it is all they hold and a content block follows.
function removal(t, c) {
    const list = c.subslides.parts, k = c.subslides.index
    if (list.filter(p => t.slice(p[0], p[1]).trim() !== "").length === 1)
        return t[c.args.close + 1] === "[" ? replacing(c.args.open, c.args.close + 1, "")
                                           : replacing(c.args.open + 1, c.args.close, "")
    if (k > 0)
        return replacing(list[k - 1][1], list[k][1], "")
    return replacing(nextText(t, list[0][0]), nextText(t, list[1][0]), "")
}

// The words of an offer: on a button ("Show all 5 steps") and once done (in a toast).
function label(wanted) {
    return wanted.remove ? "Remove subslides: " + wanted.now
         : wanted.now !== null && wanted.now > wanted.count ? "Lower subslides: to " + wanted.count
         : "Show all " + wanted.count + " steps"
}
function done(wanted) {
    return wanted.remove ? "Took away subslides: " + wanted.now + " (the steps make " + wanted.count + ")"
         : "The slide has " + wanted.count + " steps (subslides: " + wanted.count + ")"
}
