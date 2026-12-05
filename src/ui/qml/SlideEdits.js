.pragma library
.import "SlideText.js" as SlideText
.import "Snippets.js" as Snippets

// The edits of whole slides (SlideText.js finds them): deleted, duplicated, moved before another,
// and new ones. Each is one replacement, {from, to, text, cursor}: replace [from, to) with text
// and put the cursor at cursor (a position in the new text), so that it is one step to undo.

// The new slides: a call as the deck's slides are made (typslides' #slide by default), or a
// heading in a deck of headings; "${}" is where the cursor goes, the title, and Tab goes on to
// the body's places (Snippets.js), then out of the slide.
const kinds = {
    plain: { body: "${}\n", heading: "${}\n" },
    steps: { body: "- ${First point}\n#pause\n- ${Second point}\n#pause\n- ${Third point}\n",
             heading: "- ${First point}\n#pause\n- ${Second point}\n#pause\n- ${Third point}" },
    formula: { body: "$ ${a^2 + b^2 = c^2} $\n", heading: "$ ${a^2 + b^2 = c^2} $" }
}
// A beamer deck's (a LaTeX file's): a frame, its title first.
const beamerKinds = {
    plain: "  ${}\n",
    steps: "  \\begin{itemize}\n    \\item<1-> ${First point}\n    \\item<2-> ${Second point}\n"
           + "    \\item<3-> ${Third point}\n  \\end{itemize}\n",
    formula: "  \\[ ${a^2 + b^2 = c^2} \\]\n"
}

// The palette's commands on the slide at the cursor, and to go from slide to slide past their
// steps (SlideCommands.qml and the pages run them).
const commands = [
    { text: "Slide: select it", icon: "file", action: "slide-select" },
    { text: "Slide: duplicate it", icon: "copy", action: "slide-duplicate" },
    { text: "Slide: delete it", icon: "trash", action: "slide-delete" },
    { text: "Slide: move it up", icon: "chevronUp", action: "slide-up", keys: "Ctrl+Alt+Up" },
    { text: "Slide: move it down", icon: "chevronDown", action: "slide-down", keys: "Ctrl+Alt+Down" },
    { text: "Next slide (past its steps)", icon: "chevronRight", action: "slide-next", keys: "Ctrl+PgDown" },
    { text: "Previous slide", icon: "arrowLeft", action: "slide-previous", keys: "Ctrl+PgUp" }
]

// The one replacement that turns before into after (what they share at both ends left alone).
function difference(before, after, cursor) {
    let a = 0
    while (a < before.length && a < after.length && before[a] === after[a])
        ++a
    let b = 0
    while (b < before.length - a && b < after.length - a
           && before[before.length - 1 - b] === after[after.length - 1 - b])
        ++b
    return { from: a, to: before.length - b, text: after.slice(a, after.length - b), cursor: cursor }
}

// What goes when a slide is deleted: the slide and the blank lines after it; the last one takes
// the blank lines before it instead, the text still ending its line.
function removedRange(t, slide) {
    const rest = t.slice(slide.end)
    const to = slide.end + rest.length - rest.replace(/^\s+/, "").length
    if (to < t.length || slide.start === 0)
        return [slide.start, to]
    const before = t.slice(0, slide.start).replace(/\s+$/, "").length
    return [before, before === 0 ? to : to - (t.endsWith("\n") ? 1 : 0)]
}

function remove(t, slide) {
    const range = removedRange(t, slide)
    const after = t.slice(0, range[0]) + t.slice(range[1])
    return difference(t, after, Math.min(range[0], after.length))
}

// A copy of the slide after it, the cursor at its place in the copy.
function duplicate(t, slide, cursor) {
    const copy = "\n\n" + t.slice(slide.start, slide.end)
    const inside = Math.max(0, Math.min(cursor, slide.end) - slide.start)
    return { from: slide.end, to: slide.end, text: copy, cursor: slide.end + 2 + inside }
}

// Slide i moved to before slide j (after the last when j is the number of slides), the cursor
// keeping its place in it; null when it would not move.
function moveTo(t, list, i, j, cursor) {
    if (i < 0 || i >= list.length || j < 0 || j > list.length || j === i || j === i + 1)
        return null
    const slide = list[i]
    const body = t.slice(slide.start, slide.end)
    const range = removedRange(t, slide)
    const without = t.slice(0, range[0]) + t.slice(range[1])
    const removed = range[1] - range[0]
    let at, text
    if (j < list.length) {
        at = list[j].start - (j > i ? removed : 0)
        text = body + "\n\n"
    } else {
        const last = list[list.length - 1]
        at = last.end - removed
        text = "\n\n" + body
    }
    const after = without.slice(0, at) + text + without.slice(at)
    const inside = Math.max(0, Math.min(cursor, slide.end) - slide.start)
    return difference(t, after, at + (j < list.length ? 0 : 2) + inside)
}

// Slide i one place up (-1) or down (1).
function move(t, list, i, direction, cursor) {
    return moveTo(t, list, i, direction < 0 ? i - 1 : i + 2, cursor)
}

// A new slide of a kind (as in kinds): written as the deck's are, after the slide the cursor is
// in, else at the cursor (at) as a paragraph of its own. Its Tab stops are in the text written.
function newSlide(t, list, at, kind, language = "typst") {
    const k = kinds[kind] || kinds.plain
    const headings = list.length > 0 && list[0].heading
    const template = language === "latex"
                   ? "\\begin{frame}{${}}\n" + (beamerKinds[kind] || beamerKinds.plain) + "\\end{frame}"
                   : headings ? "== ${}\n\n" + k.heading : "#slide(title: [${}])[\n" + k.body + "]"
    // The last place just after it: Tab out of the slide, then a plain Tab (as Insert's).
    const written = Snippets.parse(template + "${}")
    const i = SlideText.slideAt(list, at)
    if (i < 0)
        return { block: true, text: written.text, cursor: written.cursor, stops: written.stops }
    const end = list[i].end
    return { from: end, to: end, text: "\n\n" + written.text, cursor: end + 2 + written.cursor,
             stops: Snippets.shifted(written.stops, 2) }
}

// A speaker note (`// NOTE: `) at the end of the slide's body, on a line of its own before its
// closing "]" (indented as the body's last line), the cursor after it; a heading's slide's after
// its last line.
function speakerNote(t, slide, language = "typst") {
    if (language === "latex") { // beamer's \note{}, on a line of its own before \end{frame}
        const close = t.lastIndexOf("\\end", slide.end - 1)
        const line = SlideText.lineStart(t, close)
        const at = t.slice(line, close).trim() === "" ? line : close
        const text = (at === line ? "  " : "\n  ") + "\\note{}\n"
        return { from: at, to: at, text: text, cursor: at + text.length - 2 }
    }
    const note = "// NOTE: "
    if (slide.heading || t[slide.end - 1] !== "]")
        return { from: slide.end, to: slide.end, text: "\n" + note, cursor: slide.end + 1 + note.length }
    const close = slide.end - 1
    const closeLine = SlideText.lineStart(t, close)
    const own = t.slice(closeLine, close).trim() === ""
    const last = own ? t.slice(slide.start, closeLine).replace(/\s+$/, "") : t.slice(slide.start, close)
    const lastLine = last.slice(last.lastIndexOf("\n") + 1)
    const indent = /^[ \t]*/.exec(own && last.indexOf("\n") >= 0 ? lastLine : t.slice(closeLine, close))[0]
    if (own)
        return { from: closeLine, to: closeLine, text: indent + note + "\n", cursor: closeLine + indent.length + note.length }
    const text = "\n" + indent + note + "\n"
    return { from: close, to: close, text: text, cursor: close + 1 + indent.length + note.length }
}
