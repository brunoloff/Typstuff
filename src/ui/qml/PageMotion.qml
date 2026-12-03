import QtQuick
import Typstuff
import "ClickPlaces.js" as ClickPlaces

// Moving the cursor while the pages are the active side, as the pages show the text rather than
// as the source has it. Left and Right step to the next place the cursor visibly moves to (over
// markup and code that draw nothing), stopping on entering an equation (its lens opens on Enter
// or a click) and passing it whole on the next press.
// Up and Down go a line of the pages up or down (an equation counting as one line), keeping the
// column they started from; Home and
// End go to the ends of the pages' line. With select, the selection's other end stays.
QtObject {
    id: motion
    required property var editor // EditorPane
    // Up or Down onto text from another file (an included one, or the file including this one):
    // the cursor goes on there, in that file.
    signal crossFile(string path, int position)

    // Onto the pages from a place that shows nothing there (code, a blank line): the cursor goes
    // to the text its faint caret stands at, so that what is typed goes where it shows. (Text
    // typed ahead of the pages has an exact caret, at the end of what they show.)
    function toShownText(carets) {
        if (carets.length === 0 || carets.some(c => c.exact))
            return
        const c = carets[0]
        const found = Workspace.carets.positionAt(c.page, c.x, c.top + c.height / 2)
        if (found.path === undefined || found.path === "")
            return
        if (found.path === editor.path)
            editor.moveCursor(found.position, false)
        else
            crossFile(found.path, found.position)
    }

    property real stickyX: -1
    property bool moving: false

    readonly property Connections forget: Connections {
        target: motion.editor
        // Any other move ends a run of Up and Down.
        function onCursorPositionChanged() {
            const arriving = motion.arriving
            if (arriving) { // after Up or Down into another file: the run goes on there
                motion.arriving = null
                if (motion.editor.path === arriving.path
                        && motion.editor.cursorPosition === arriving.position) {
                    motion.onPage = arriving.page
                    return
                }
            }
            if (!motion.moving) {
                motion.stickyX = -1
                motion.onPage = -1
            }
        }
    }

    // The page the cursor was last moved to here: text shown on several pages (a table's repeated
    // header) is taken there.
    property int onPage: -1
    // Where Up or Down went in another file, until the cursor is there: {path, position, page}.
    property var arriving: null
    // A click on the pages: the page clicked, until the click's place is known; and where it was
    // ({page, x, y} in points).
    property int clickedPage: -1
    property var clickedAt: null
    function clicked(page, x, y) {
        clickedPage = page
        clickedAt = { page: page, x: x, y: y }
    }
    // Where the click's place puts the cursor (ClickPlaces.js: by an equation, or into one).
    function clickTarget(path, position, onText) {
        return ClickPlaces.target(Workspace.carets, path, position, onText, clickedAt)
    }
    // The click's place: of text shown on several pages (an animated slide's), the copy clicked
    // is the one the cursor is on, for the view and for Up and Down.
    function clickedTo(path, position) {
        const page = clickedPage
        clickedPage = -1
        if (page < 0)
            return
        if (path === editor.path && position === editor.cursorPosition)
            onPage = page
        else
            arriving = { path: path, position: position, page: page }
    }
    function moveTo(position, select, page) {
        if (page !== undefined)
            onPage = page
        moving = true
        editor.moveCursor(position, select)
        moving = false
    }
    function caret(position) { return Workspace.carets.caretNear(editor.path, position, onPage) }
    function samePlace(a, b) {
        if (a.page === undefined || b.page === undefined)
            return a.page === b.page
        return a.page === b.page && Math.abs(a.x - b.x) < 0.3 && Math.abs(a.top - b.top) < 0.3
    }

    function horizontal(direction, select) {
        if (!select && editor.hasSelection) { // a selection collapses to its side first
            editor.setCursor(direction < 0 ? editor.selectionStart : editor.selectionEnd)
            return
        }
        const from = editor.cursorPosition
        const position = nextPlace(from, direction, select)
        if (position !== from)
            moveTo(position, select)
    }
    // The next position from `from` where the cursor visibly moves: on text, passing over code
    // (a link's #link(…)[ shows nothing, and the cursor in it would only stand at the nearest
    // text), unless there is no text within reach (then a character on); or the edge of an
    // equation, which the next step passes whole (its lens, opened, takes the keys instead).
    function nextPlace(from, direction, select) {
        const inside = select ? ({}) : Workspace.carets.equationAt(editor.path, from)
        if (inside.start !== undefined)
            return direction > 0 ? inside.end : inside.start
        const here = caret(from)
        let fallback = -1
        for (let position = from + direction, step = 0;
             step < 64 && position >= 0 && position <= editor.length; position += direction, ++step) {
            if (!select && Workspace.carets.equationAt(editor.path, position).start !== undefined)
                return position
            const k = caret(position)
            if (samePlace(k, here))
                continue
            if (k.exact)
                return position
            if (fallback < 0)
                fallback = position
        }
        if (fallback >= 0)
            return fallback
        // Deep in code, with no text within reach: on through the code a character at a time.
        return Math.max(0, Math.min(from + direction, editor.length))
    }

    // The place ({path, position, page}) a line of the pages below (direction 1) or above (-1)
    // the cursor, or null when there is none. It may be in another file (text from an included
    // file, or around it) or on another page. "Below" is as the pages show it, not as the source
    // has it: a table's header repeated on each page comes after the rows above it there.
    function lineFrom(direction) {
        const c = caret(editor.cursorPosition)
        if (c.page === undefined)
            return null
        if (stickyX < 0)
            stickyX = c.x
        // Further and further from the cursor's line until the nearest text is on another one:
        // past a tall equation, a figure or a heading's space if need be, then on other pages.
        const stride = Math.max(2.5, c.height * 0.45)
        const height = Workspace.carets.pageHeight(c.page)
        for (let y = c.top + c.height * (direction > 0 ? 0.6 : 0.4) + direction * stride;
             y >= 0 && y <= height; y += direction * stride) {
            const found = placeOn(c.page, y, c, direction)
            if (found)
                return found
        }
        for (let page = c.page + direction, n = 0; n < 3 && page >= 0; page += direction, ++n) {
            const bottom = Workspace.carets.pageHeight(page)
            for (let y = direction > 0 ? 0 : bottom; y >= 0 && y <= bottom; y += direction * c.height) {
                const found = placeOn(page, y, c, direction)
                if (found)
                    return found
            }
        }
        return null
    }
    // The text at a point of a page if it is on a line beyond the cursor's (c), else null.
    function placeOn(page, y, c, direction) {
        const found = Workspace.carets.positionAt(page, stickyX, y)
        if (found.path === undefined)
            return null
        // Not the main text (a running header, a page number, the outline, a template's
        // "Chapter 2"): passed over, on to the main text beyond it.
        if (found.aside)
            return null
        const place = { path: found.path, position: found.position, page: page }
        if (found.path !== editor.path)
            return place
        const now = editor.cursorPosition
        // An equation counts as one line, limits and fractions and all: out of it, not within.
        const inside = Workspace.carets.equationAt(editor.path, now)
        if (found.position === now
                || inside.start !== undefined && found.position >= inside.start && found.position <= inside.end)
            return null
        if (page !== c.page)
            return place
        // Another line when the middles are apart by half the taller caret: a subscript's
        // caret, low and short, is on the same line as the text beside it.
        const k = Workspace.carets.caretNear(editor.path, found.position, page)
        const apart = (k.top + k.height / 2) - (c.top + c.height / 2)
        return k.page === page && direction * apart > Math.max(c.height, k.height) * 0.5 ? place : null
    }

    function vertical(direction, select) {
        const target = lineFrom(direction)
        if (!target)
            return
        if (target.path === editor.path)
            moveTo(target.position, select, target.page)
        else if (!select) { // a selection stays within its file
            arriving = target
            crossFile(target.path, target.position)
        }
    }

    // The furthest place of this file on the caret's line, that way: the line's edge can be drawn
    // by a function defined elsewhere (a proof's box from #let proof), which is not this text.
    function furthestHere(c, direction) {
        let best = null
        for (let step = 1; step <= 200; ++step) {
            const f = Workspace.carets.positionAt(c.page, c.x + direction * step * 4, c.top + c.height / 2)
            if (f.path !== editor.path)
                continue
            const k = caret(f.position)
            if (k.page === c.page && Math.abs(k.top + k.height / 2 - (c.top + c.height / 2)) < c.height / 2
                    && (!best || (direction > 0 ? f.position > best.position : f.position < best.position)))
                best = f
        }
        return best
    }
    // Ctrl+Home (-1) and Ctrl+End (1): the first text of the first page, or the last text of the
    // last (the source's own start is often code that shows nothing, or shows pages later).
    function documentEdge(direction, select, pages) {
        if (pages === 0)
            return
        const page = direction < 0 ? 0 : pages - 1
        const far = direction < 0 ? 0 : 1e6
        const found = Workspace.carets.positionAt(page, far, far)
        if (found.path === undefined)
            return
        if (found.path === editor.path)
            moveTo(found.position, select, page)
        else if (!select) {
            arriving = { path: found.path, position: found.position, page: page }
            crossFile(found.path, found.position)
        }
    }
    // Home (-1) and End (1): the start or end of the pages' line the cursor is on.
    function lineEdge(direction, select) {
        const c = caret(editor.cursorPosition)
        if (c.page === undefined)
            return
        let found = Workspace.carets.positionAt(c.page, direction < 0 ? -1e6 : 1e6, c.top + c.height / 2)
        if (found.path !== editor.path)
            found = furthestHere(c, direction)
        if (!found)
            return
        // A line that ends (or starts) with math, a proof's box say: past all of it, not in it.
        const equation = Workspace.carets.equationAt(editor.path, found.position)
        let position = equation.start === undefined ? found.position : direction > 0 ? equation.end : equation.start
        // A line ending in a link's text: End goes past the link, so that typing goes on after it
        // (again from there, the end of its text: so a link can be left at a paragraph's end).
        const link = direction > 0 ? editor.source.linkAt(position) : ({})
        if (link.bodyEnd !== undefined && position === link.bodyEnd)
            position = link.end
        // Home on a heading or a list item: after its marker (`== `, `- `), where the text the
        // caret shows starts, as Home in the source does.
        const marker = direction < 0 ? /^[ \t]*(=+|[-+]|\d+\.)[ \t]+/.exec(editor.textRange(position, position + 16)) : null
        if (marker)
            position += marker[0].length
        if (position !== editor.cursorPosition)
            moveTo(position, select)
    }
}
