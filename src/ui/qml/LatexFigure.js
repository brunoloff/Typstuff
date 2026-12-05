.pragma library

// A LaTeX figure environment as its card edits it (FigureCard.qml does Typst's): the
// \includegraphics in it, its width as a share of the line (0.8\linewidth), and the placement
// in the `[htbp]` after \begin{figure}. Positions are UTF-16; figure is the inspection's call
// for the environment, text its source.

const placements = ["", "h", "t", "b", "p", "htbp"]
const placementNames = ["default", "here", "top", "bottom", "a page of floats", "anywhere"]

// The figure's \includegraphics: {at (the command's start), file: {start, end}}, or null.
function graphicIn(text, figure) {
    const pattern = /\\includegraphics\s*(\[[^\]]*\])?\s*\{([^}\n]*)\}/g
    pattern.lastIndex = figure.range.start
    const m = pattern.exec(text)
    if (!m || m.index + m[0].length > figure.range.end)
        return null
    const end = m.index + m[0].length - 1
    return { at: m.index, file: { start: end - m[2].length, end: end } }
}

// A width as a percentage of the line: "0.8\linewidth" 80, "\textwidth" 100; NaN for others.
function widthPercent(value) {
    const m = /^\s*(\d*\.?\d*)\s*\\(linewidth|textwidth|columnwidth)\s*$/.exec(value)
    if (!m)
        return NaN
    return m[1] === "" ? 100 : Math.round(Number(m[1]) * 100)
}

// A percentage of the line as LaTeX writes it: 80 "0.8\linewidth", 100 "\linewidth".
function widthText(percent) {
    return percent >= 100 ? "\\linewidth" : String(Math.round(percent) / 100) + "\\linewidth"
}

// The `[…]` after \begin{figure}: {start, end, value}, or {start: end: (after the braces),
// value: ""} when there is none.
function placementOf(text, figure) {
    const m = /^\\begin\s*\{[A-Za-z*]+\}([ \t]*\[([^\]\n]*)\])?/.exec(text.slice(figure.range.start, figure.range.end))
    if (!m)
        return null
    const end = figure.range.start + m[0].length
    return m[1] ? { start: end - m[1].trim().length, end: end, value: m[2].trim() }
                : { start: end, end: end, value: "" }
}

// The edit giving the figure a placement ("" none), or null when it has it already.
function placementEdit(text, figure, value) {
    const now = placementOf(text, figure)
    if (!now || now.value === value)
        return null
    return { from: now.start, to: now.end, text: value === "" ? "" : "[" + value + "]" }
}
