.pragma library
.import "LineMoves.js" as LineMoves
.import "SlideEdits.js" as SlideEdits

// A paragraph or list item dragged by its handle on the pages: the block at a place, and the one
// edit that moves it to before or after another block, made of Alt+Up / Alt+Down's own steps
// (LineMoves.js) so that it never leaves a slide or a block, never merges paragraphs and keeps
// the blank lines between them.

// The lines of the block at position: {from, to, first} (from the first line's start to the
// last line's end, and the first line's index), or null on a blank line or a line that opens or
// closes a call or block (`#slide(...)[`, `]`), which do not move on the pages.
// language: the file's (LineMoves.js).
function blockAt(text, position, language = "typst") {
    const lines = text.split("\n")
    const i = LineMoves.covered(lines, position, position)[0]
    if (i < 0 || LineMoves.blank(lines[i]) || LineMoves.depth(lines[i], language) !== 0)
        return null
    const [a, b] = LineMoves.paragraphOf(lines, i, language)
    const from = lines.slice(0, a).reduce((s, l) => s + l.length + 1, 0)
    const to = from + lines.slice(a, b + 1).join("\n").length
    return { from: from, to: to, first: a }
}

// The edit moving the block [from, to] (as blockAt gives it) past the block at target, so that
// it ends up after it (target below) or before it (target above): {from, to, text, shift}, shift
// being how far the block's text moved; null when the target is the block itself, is no block,
// or cannot be reached (out of the block's slide, say).
function moveTo(text, block, target, language = "typst") {
    const goal = blockAt(text, target, language)
    if (!goal || goal.from === block.from)
        return null
    const direction = goal.from > block.from ? 1 : -1
    // How much text the block has to pass: up to the target's end, or back to its start.
    const distance = direction > 0 ? goal.to - block.to : block.from - goal.from
    let now = text
    let from = block.from
    let to = block.to
    let moved = 0
    for (let step = 0; step < 1000 && Math.abs(moved) < distance; ++step) {
        const edit = LineMoves.move(now, from, to, direction, true, language)
        if (!edit)
            return null
        now = now.slice(0, edit.from) + edit.text + now.slice(edit.to)
        from += edit.shift
        to += edit.shift
        moved += edit.shift
    }
    const edit = SlideEdits.difference(text, now, 0)
    return { from: edit.from, to: edit.to, text: edit.text, shift: moved }
}
