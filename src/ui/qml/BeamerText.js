.pragma library

// A beamer deck's slides, read from its source (SlideText.js reads Typst's): each frame,
// `\begin{frame}` to `\end{frame}`, from its line's start to just after its `\end{frame}`; and its
// overlays: `\pause`, and `\only`, `\uncover`, `\visible`, `\invisible`, `\onslide`, `\alt`,
// `\alert` and `\item` with an overlay specification (`<2->`, `<-3>`, `<1,3>`, `<+->`). A slide
// is {start, end, name: "frame", heading: false}, as SlideText's are; positions are UTF-16.

function lineStart(t, i) { return t.lastIndexOf("\n", i - 1) + 1 }

// Whether a position is in a comment: a `%` (not `\%`) before it on its line.
function commented(t, i) {
    return /(^|[^\\])%/.test(t.slice(lineStart(t, i), i))
}

// The frames of a text, in order; none without `\begin{frame}` (found at once).
function slides(t) {
    if (!/\\begin\s*\{frame\}/.test(t))
        return []
    const out = []
    const marks = /\\(begin|end)\s*\{frame\}/g
    let open = -1
    for (let m = marks.exec(t); m; m = marks.exec(t)) {
        if (commented(t, m.index))
            continue
        if (m[1] === "begin" && open < 0)
            open = m.index
        else if (m[1] === "end" && open >= 0) {
            out.push({ start: lineStart(t, open), end: m.index + m[0].length, name: "frame", heading: false })
            open = -1
        }
    }
    return out
}

// The first step an overlay specification names: its first number, 1 for one that starts open
// ("-3"); `next` for an incremental one ("+-": the step after the last; "." the last).
function firstStep(spec, next) {
    const s = spec.trim()
    if (s.startsWith("+"))
        return next
    if (s.startsWith("."))
        return Math.max(1, next - 1)
    const number = /\d+/.exec(s)
    return s.startsWith("-") || !number ? 1 : parseInt(number[0])
}

// The steps of a frame, in order: {position (its backslash), number, kind ("pause", "only",
// "uncover", ...), shown (where what it reveals starts)}, as SlideText.steps gives Typst's. A
// `\pause` starts the step after the pauses before it.
function steps(t, slide) {
    const out = []
    const pattern = /\\(pause)\b|\\(only|uncover|visible|invisible|onslide|alt|alert|item)\s*<([^>\n]*)>/g
    pattern.lastIndex = slide.start
    let pauses = 0
    let next = 1
    for (let m = pattern.exec(t); m && m.index < slide.end; m = pattern.exec(t)) {
        if (commented(t, m.index))
            continue
        const after = /[^\s{]/g
        after.lastIndex = m.index + m[0].length
        const shown = after.exec(t)
        const number = m[1] ? ++pauses + 1 : firstStep(m[3], next)
        next = Math.max(next, number + 1)
        out.push({ position: m.index, number: number, kind: m[1] || m[2], shown: shown ? shown.index : m.index })
    }
    return out
}
