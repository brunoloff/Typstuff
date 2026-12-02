import QtQuick
import PeerType

// Where each file was left in the source editor (its cursor and how far it was scrolled), so
// that going back to a file goes back there. Kept while the project is open.
QtObject {
    id: places
    required property var area      // the editor's text area
    required property Flickable flick
    required property string path   // the file the editor shows
    required property var source    // the editor's TypstEditor: its path changes before `path`
    property var saved: ({})        // path -> {cursor, contentY}
    property string current: ""     // the file the editor's cursor and scroll belong to
    property bool restoring: false

    // A file's place, or null when it has none yet.
    function placeOf(file) { return saved[file] || null }
    function forget() { saved = ({}); current = path }
    // Loading another file moves the cursor and the scroll before `path` follows (the editor's
    // own path has changed already): those moves belong to no file. Nor does the scroll until it
    // is put back.
    function record(scrolled) {
        if (source.path !== current || path !== current || path === "" || scrolled && restoring)
            return
        const place = saved[path] || { cursor: 0, contentY: 0 }
        if (scrolled)
            place.contentY = flick.contentY
        else
            place.cursor = area.cursorPosition
        saved[path] = place
    }
    // The scroll, once the file's text is laid out (its cursor is put back at once); the cursor
    // in view whatever the scroll was, with lines around it.
    function restoreScroll() {
        const place = saved[path]
        const highest = Math.max(0, flick.contentHeight - flick.height)
        if (place)
            flick.contentY = Math.max(0, Math.min(place.contentY, highest))
        const r = area.positionToRectangle(area.cursorPosition)
        const margin = 3 * r.height // its line not flush with an edge, nor cut off by it
        if (r.y < flick.contentY + margin || r.y + r.height > flick.contentY + flick.height - margin)
            flick.contentY = Math.max(0, Math.min(r.y - flick.height / 3, highest))
        restoring = false
    }

    onPathChanged: {
        current = path
        const place = saved[path]
        // Before the cursor moves: the scroll that moving it brings is not the file's.
        restoring = true
        // The file's text is in already; loading it left the cursor at its end, so a file not
        // seen yet starts at its top (a jump into it moves the cursor after this).
        area.cursorPosition = place ? Math.max(0, Math.min(place.cursor, area.length)) : 0
        Qt.callLater(restoreScroll)
    }
    readonly property Connections cursorMoves: Connections {
        target: places.area
        function onCursorPositionChanged() { places.record(false) }
    }
    readonly property Connections scrolls: Connections {
        target: places.flick
        function onContentYChanged() { places.record(true) }
    }
    readonly property Connections projects: Connections {
        target: Workspace
        function onOpened() { places.forget() }
    }
}
