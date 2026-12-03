import QtQuick
import PeerType

// The mouse on the preview's pages, as in a word processor: a click puts the editor's cursor at
// the text clicked (Ctrl+click also makes the source active), Shift+click extends the selection,
// a double click selects the word there and a triple click its line, Alt+click its sentence
// (dragging on extends by words, lines or sentences), a drag selects text, scrolling the pages when it reaches the top or bottom,
// and the right button asks for the edit menu. Any press gives the keyboard to the editor.
MouseArea {
    id: mouse
    // The pages; each delegate offers pageScale and the sheet item it draws on.
    required property ListView list
    // The source lens, whose clicks are its own.
    property Item lens: null
    // The editor (EditorPane), whose selection Shift+click and word or line dragging extend.
    required property var editor

    signal clickedAt(int page, real x, real y, bool control)
    signal selected(string path, int anchor, int position)
    // A double ("word"), triple ("line") or Alt ("sentence") click at a source position.
    signal unitClicked(string path, int position, string unit)
    // Ctrl+wheel: zoom by this many steps (in or out).
    signal zoomed(real steps)
    // One page at a time: the wheel steps a page (a notch, or a touchpad's swipe of 100 px),
    // once it has scrolled through a page taller than the view (scrollInPage(dy), false at its
    // end or when it fits); Shift+wheel steps five. pageStep's direction is the pages to go on
    // (back when negative).
    property bool single: false
    property var scrollInPage: dy => false
    signal pageStep(int direction)
    property real wheelRest: 0
    // Any press on the pages, and the right button's (with the source position under it, and
    // the page it is on: of text shown on several pages, the copy clicked).
    signal pressedOnPage()
    signal contextRequested(var found, real x, real y, int page)

    property var anchorPlace: null // {path, position} where the drag started
    property bool dragging: false
    property point pressedAt
    property point last
    // Counting clicks in a row: 1, 2 (a word), 3 (a line), then 1 again.
    property int clicks: 0
    property real lastPressTime: 0
    property bool counted: false // this press selected a word or line: no click follows
    property string unit: "" // "word", "line" or "sentence" while such a click drags
    property int unitAnchor: 0

    cursorShape: Qt.IBeamCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onWheel: wheel => {
        if (wheel.modifiers & Qt.ControlModifier) {
            zoomed(wheel.angleDelta.y / 120)
            return
        }
        // Scrolling: 120 pixels a notch (the list's own step is slow); a touchpad's movement as
        // it is, sideways too when the pages are wider than the view.
        const dy = wheel.pixelDelta.y !== 0 ? wheel.pixelDelta.y : wheel.angleDelta.y / 120 * 120
        const dx = wheel.pixelDelta.x !== 0 ? wheel.pixelDelta.x : wheel.angleDelta.x / 120 * 120
        // One page at a time, Shift+wheel turns five pages a notch (some systems send it sideways).
        const fast = single && (wheel.modifiers & Qt.ShiftModifier)
        if (fast) {
            turn(dy !== 0 ? dy / 120 : dx / 120, 5)
            return
        }
        if (dx !== 0 && list.contentWidth > list.width)
            list.contentX = Math.max(list.originX, Math.min(list.contentX - dx, list.originX + list.contentWidth - list.width))
        if (single && scrollInPage(-dy)) {
            wheelRest = 0
            return
        }
        if (single) {
            turn(wheel.pixelDelta.y !== 0 ? wheel.pixelDelta.y / 100 : wheel.angleDelta.y / 120, 1)
            return
        }
        const highestY = list.originY + list.contentHeight + list.bottomMargin - list.height
        const lowestY = list.originY - list.topMargin
        list.contentY = Math.max(lowestY, Math.min(list.contentY - dy, Math.max(lowestY, highestY)))
    }

    // In notches (a touchpad's 100 px is one): notches that come as one event (a quick turn of
    // the wheel) are each a step of `pages` pages.
    function turn(notchesTurned, pages) {
        wheelRest += notchesTurned
        const notches = Math.trunc(wheelRest)
        wheelRest -= notches
        for (let i = 0; i < Math.abs(notches); ++i)
            pageStep(notches > 0 ? -pages : pages)
    }

    // The page under (mx, my) and the point on it in points; a point between pages or past
    // the ends counts as on the nearest page.
    function placeAt(mx, my) {
        if (list.count === 0)
            return null
        const cx = mx + list.contentX
        const cy = my + list.contentY
        let index = list.indexAt(cx, cy)
        if (index < 0)
            index = list.indexAt(cx, cy + list.spacing + 1)
        if (index < 0)
            index = list.indexAt(cx, cy - list.spacing - 1)
        if (index < 0)
            index = cy < list.originY ? 0 : list.count - 1
        const item = list.itemAtIndex(index)
        if (!item)
            return null
        const p = item.pagePoint(mouse, mx, my) // qmllint disable missing-property
        return { page: index, x: p.x, y: p.y }
    }
    // Off the pages: in the grey beside a page, or (one page at a time) above or below it. A
    // press there does nothing; between two pages it counts as on the nearest one.
    function offPage(mx, my) {
        const index = list.indexAt(mx + list.contentX, my + list.contentY)
        if (index < 0)
            return single
        const sheet = list.itemAtIndex(index).sheetItem // qmllint disable missing-property
        const p = sheet.mapFromItem(mouse, mx, my)
        return p.x < 0 || p.x > sheet.width
    }
    property bool ignored: false // this press was off the pages
    // The step's mark beside the page (StepMark) with an offer of `subslides:` at mx, my in item
    // (a page, and what it holds), which a press there takes; null when there is none.
    function offerAt(item, mx, my) {
        for (const child of item ? item.children : []) {
            const mark = child.objectName === "stepMark" && child.offers ? child : null
            const found = mark ? (mark.contains(mark.mapFromItem(mouse, mx, my)) ? mark : null) : offerAt(child, mx, my)
            if (found)
                return found
        }
        return null
    }
    function sourceAt(mx, my) {
        const place = placeAt(mx, my)
        if (!place)
            return null
        const found = Workspace.carets.positionAt(place.page, place.x, place.y)
        return found.path === undefined ? null : found
    }
    function extend() {
        const found = sourceAt(last.x, last.y)
        if (!found)
            return
        if (unit !== "" && found.path === editor.path)
            editor.selectUnits(unitAnchor, found.position, unit)
        else if (unit === "" && anchorPlace && found.path === anchorPlace.path)
            selected(found.path, anchorPlace.position, found.position)
    }

    onPressed: event => {
        if (lens && lens.visible && lens.contains(lens.mapFromItem(mouse, event.x, event.y))) {
            event.accepted = false
            return
        }
        ignored = event.button === Qt.LeftButton && offPage(event.x, event.y)
        if (ignored) {
            const mark = offerAt(list.itemAtIndex(list.indexAt(event.x + list.contentX, event.y + list.contentY)), event.x, event.y)
            if (mark)
                mark.taken()
            return
        }
        // Read before the keyboard comes back to the text (from a field in the dock, say), which
        // can move the pages under the pointer.
        const place = event.button === Qt.RightButton ? placeAt(event.x, event.y) : null
        const found = place ? sourceAt(event.x, event.y) : null
        pressedOnPage()
        if (event.button === Qt.RightButton) {
            contextRequested(found, event.x, event.y, place ? place.page : -1)
            return
        }
        // Shift+click: the selection runs from where it was anchored to here, and on with a drag.
        if ((event.modifiers & Qt.ShiftModifier) && !counted) {
            const found = sourceAt(event.x, event.y)
            if (found && found.path === editor.path) {
                anchorPlace = { path: found.path, position: editor.anchorPosition }
                editor.moveCursor(found.position, true)
                pressedAt = Qt.point(event.x, event.y)
                last = pressedAt
                dragging = false
                unit = ""
                clicks = 1
                lastPressTime = 0
                counted = true // no click on release
                return
            }
        }
        if (event.modifiers & Qt.AltModifier && unitPress(event.x, event.y, "sentence"))
            return
        const now = Date.now()
        const again = now - lastPressTime < Qt.styleHints.mouseDoubleClickInterval // qmllint disable missing-property
                      && Math.hypot(event.x - pressedAt.x, event.y - pressedAt.y) < 5
        clicks = again ? clicks % 3 + 1 : 1
        lastPressTime = now
        pressedAt = Qt.point(event.x, event.y)
        last = pressedAt
        counted = clicks > 1
        dragging = false
        unit = ""
        anchorPlace = null
        if (counted) {
            unitPress(event.x, event.y, clicks === 2 ? "word" : "line")
            return
        }
        anchorPlace = sourceAt(event.x, event.y)
    }
    // A press selecting a word, line or sentence (a drag goes on by them); false off the text.
    function unitPress(x, y, kind) {
        const found = sourceAt(x, y)
        if (!found)
            return false
        pressedAt = Qt.point(x, y)
        last = pressedAt
        dragging = false
        counted = true // no click on release
        unit = kind
        unitAnchor = found.position
        unitClicked(found.path, found.position, unit)
        return true
    }
    onPositionChanged: event => {
        if (ignored || counted && unit === "" && !anchorPlace)
            return
        last = Qt.point(event.x, event.y)
        if (!dragging && Math.hypot(event.x - pressedAt.x, event.y - pressedAt.y) < 4)
            return
        dragging = true
        extend()
    }
    onReleased: event => {
        if (event.button === Qt.RightButton)
            return
        if (ignored) {
            ignored = false
            return
        }
        if (counted) {
            counted = false
            dragging = false
            unit = ""
            return
        }
        if (!dragging) {
            const place = placeAt(event.x, event.y)
            if (place)
                clickedAt(place.page, place.x, place.y, (event.modifiers & Qt.ControlModifier) !== 0)
        }
        dragging = false
    }

    // Dragging past the top or bottom scrolls, and the selection follows.
    Timer {
        interval: 30
        repeat: true
        running: mouse.dragging && (mouse.last.y < 24 || mouse.last.y > mouse.height - 24)
        onTriggered: {
            const step = mouse.last.y < 24 ? -(24 - mouse.last.y) : mouse.last.y - (mouse.height - 24)
            const lowest = mouse.list.originY - mouse.list.topMargin
            const highest = Math.max(lowest, mouse.list.originY + mouse.list.contentHeight
                                     + mouse.list.bottomMargin - mouse.list.height)
            mouse.list.contentY = Math.max(lowest, Math.min(highest, mouse.list.contentY + step))
            mouse.extend()
        }
    }
}
