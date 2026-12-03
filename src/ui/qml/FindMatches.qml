import QtQuick
import Typstuff

// The find bar's matches in the file the editor shows: found again as the text, the file or the
// options change, the current one selected in the source, and where they all show on the pages.
Item {
    id: finder
    required property var editor // EditorPane
    property bool active: false
    property string query: ""
    property bool matchCase: false
    property bool wholeWord: false
    readonly property var options: ({ matchCase: matchCase, wholeWord: wholeWord })
    property var matches: [] // [{start, end}], in order
    property int current: -1 // the match selected, or -1
    // Where the matches show on the pages: [{page, x, y, width, height, current}] in points.
    property var pageAreas: []
    // Where the search starts from: the cursor when the bar opened, so that typing finds the
    // first match after it.
    property int origin: 0

    // Found again: the current match is the first at or after `from` (else the first).
    function refresh(from) {
        matches = active && query !== "" ? editor.source.find(query, options) : []
        const at = matches.findIndex(m => m.start >= from)
        current = matches.length === 0 ? -1 : Math.max(0, at)
        placeOnPages()
    }
    // To the next match (direction 1) or the one before (-1), round the file's ends.
    function step(direction) {
        if (matches.length === 0)
            return
        const n = matches.length
        current = current < 0 ? (direction > 0 ? 0 : n - 1) : (current + direction + n) % n
        show()
    }
    // The current match selected in the source and brought into view, the keyboard left where
    // it is (in the bar's field).
    function show() {
        if (current < 0)
            return
        editor.selectRange(matches[current].start, matches[current].end)
        placeOnPages()
    }
    // Only the first 200 are placed: placing each asks the pages where its text is.
    function placeOnPages() {
        const areas = []
        if (active && Workspace.previewing === "")
            matches.slice(0, 200).forEach((m, i) => {
                for (const a of Workspace.carets.areasOf(editor.path, m.start, m.end))
                    areas.push(Object.assign({ current: i === current }, a))
            })
        pageAreas = areas
    }
    function textChanged() { if (active && query !== "") refreshTimer.restart() }
    // Another file about to be loaded: the matches go at once, before the text changes under
    // their marks (which were placed out of a shorter text's range).
    function forget() {
        matches = []
        current = -1
        pageAreas = []
    }

    onQueryChanged: { refresh(origin); show() }
    onOptionsChanged: { refresh(origin); show() }
    onActiveChanged: refresh(origin)
    Timer {
        id: refreshTimer
        interval: 120
        // After an edit the match the cursor is on stays the current one.
        onTriggered: finder.refresh(finder.current >= 0 ? finder.matches[finder.current].start : finder.origin)
    }
    Connections {
        target: finder.editor
        function onContentChanged() { finder.textChanged() }
        function onPathChanged() { finder.refresh(0) }
    }
    Connections {
        target: finder.editor.source
        function onPathChanging() { finder.forget() }
    }
    Connections {
        target: Workspace
        function onCompiled() { if (finder.active) finder.placeOnPages() }
    }
}
