.pragma library

// Where a click on the pages puts the cursor, from the place the click found (on the text, or
// the place nearest it) and the click itself ({page, x, y} in points): there, except
//  - by an equation the click was beside (empty slide space): just after it, not into it (its
//    field would open for no reason);
//  - on a display equation's own area (between its glyphs, at its right edge, where the place
//    found is after its closing "$"): inside it, so that its field opens as an inline
//    formula's does, and Enter never splits it from its label.
// carets: Workspace.carets (equationAt, areasOf).
function target(carets, path, position, onText, click) {
    const equation = around(carets, path, position)
    if (equation === null)
        return position
    if (equation.block && click && onArea(carets.areasOf(path, equation.start, equation.end), click))
        return Math.min(Math.max(position, equation.start + 1), equation.end - 1)
    return onText ? position : equation.end
}

// The equation at position, or the one it is just after; null for none.
function around(carets, path, position) {
    const here = carets.equationAt(path, position)
    if (here.end !== undefined)
        return here
    const before = position > 0 ? carets.equationAt(path, position - 1) : {}
    return before.end === position ? before : null
}

// Whether the click is within the box of these areas on its page (a little round it).
function onArea(areas, click) {
    const shown = areas.filter(a => a.page === click.page)
    if (shown.length === 0)
        return false
    const left = Math.min(...shown.map(a => a.x)) - 3
    const right = Math.max(...shown.map(a => a.x + a.width)) + 3
    const top = Math.min(...shown.map(a => a.y)) - 2
    const bottom = Math.max(...shown.map(a => a.y + a.height)) + 2
    return click.x >= left && click.x <= right && click.y >= top && click.y <= bottom
}
