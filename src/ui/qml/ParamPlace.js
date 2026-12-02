.pragma library

// Where the parameter card goes, and how wide: to the right of the cursor's line when the lines
// it would lie beside leave it room (narrower than it would like, down to narrowest), so that it
// covers no code; else under the line (above it with no room below) at the width it likes.
// area: the source's text area; size: the card's {width, height, narrowest}; origin: where the
// area's (0, 0) is in the pane; room: the pane's {width, height}. Gives {x, y, width, beside}.
function place(area, size, origin, room) {
    const r = area.cursorRectangle
    const top = origin.y + r.y
    const y = Math.max(4, Math.min(top - 4, room.height - size.height - 8))
    // The right end of the text on each line beside the card.
    let right = 0
    for (let line = y - origin.y; line < y - origin.y + size.height + r.height; line += Math.max(4, r.height)) {
        const end = area.positionToRectangle(area.positionAt(area.width, line))
        right = Math.max(right, end.x)
    }
    const besideX = origin.x + right + 24
    const besideWidth = Math.min(size.width, room.width - 8 - besideX)
    if (besideWidth >= size.narrowest)
        return { x: besideX, y: y, width: besideWidth, beside: true }
    const below = top + r.height + 4
    return { x: Math.max(4, Math.min(origin.x + r.x - 12, room.width - size.width - 8)),
             y: below + size.height <= room.height - 8 ? below : Math.max(4, top - size.height - 4),
             width: size.width, beside: false }
}
