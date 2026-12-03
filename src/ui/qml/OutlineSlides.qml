import QtQuick
import PeerType
import "SlideText.js" as SlideText

// The outline's slides as things to rearrange: a right click's menu (Move up, Move down,
// Duplicate, Delete) and a row dropped on another (the slide moved to before that one), each
// one edit of the slide's whole call (SlideCommands), said in a toast with Undo. In another file
// than the open one, the file opens first.
PMenu {
    id: menu
    required property var editor // EditorPane
    signal placeChosen(string path, int position)
    readonly property SlideCommands commands: SlideCommands { editor: menu.editor }
    property var entry: null // the outline entry the menu is for
    // The open file's slides, read again when the outline or the file changes (not on each
    // keystroke: every row asks, and reading a long file takes a while).
    property var slides: []
    function readSlides() { slides = commands.slides() }
    readonly property Connections outline: Connections {
        target: Workspace
        function onOutlineChanged() { menu.readSlides() }
    }
    readonly property Connections file: Connections {
        target: menu.editor
        function onPathChanged() { menu.readSlides() }
    }
    Component.onCompleted: readSlides()

    // Whether an outline entry is a slide (a slide's call, or a heading of a touying deck).
    function isSlide(entry) {
        if (!entry || entry.kind !== "heading")
            return false
        return entry.slide || entry.path === editor.path && SlideText.slideAt(slides, entry.position) >= 0
    }
    // Runs an action on the entry's slide, its file open, and says what it did, with Undo.
    function runOn(entry, action) {
        const run = () => {
            const text = commands.text()
            commands.runAt(action, entry.position, entry.position)
            if (commands.text() !== text)
                said(entry, action)
        }
        if (entry.path === editor.path) {
            run()
            return
        }
        placeChosen(entry.path, entry.position)
        Qt.callLater(run)
    }
    readonly property var done: ({ "slide-delete": "Deleted", "slide-duplicate": "Duplicated",
                                   "slide-up": "Moved up", "slide-down": "Moved down", "slide-move": "Moved" })
    // "Deleted slide 'Its title' · Undo" along the bottom of the source.
    function said(entry, action) {
        const title = entry.text.length > 32 ? entry.text.slice(0, 31) + "…" : entry.text
        editor.showToast(done[action] + " slide “" + title + "”", [{ text: "Undo", run: () => editor.undo() }])
    }
    // Whether the menu is open for this outline entry (its row is marked meanwhile).
    function isFor(entry) {
        return visible && menu.entry !== null && entry.path === menu.entry.path && entry.position === menu.entry.position
    }
    function openFor(entry, item, x, y) {
        if (!isSlide(entry))
            return
        menu.entry = entry
        popup(item, x, y)
    }
    // The slide of row `from` dropped on row `at` (the number of rows: past the last one):
    // moved to before the first slide from that row on, in the open file.
    function drop(rows, from, at) {
        const entry = rows[from]
        if (!isSlide(entry) || entry.path !== editor.path || at === from)
            return
        const list = commands.slides()
        const next = rows.slice(at).find(e => e.path === editor.path && SlideText.slideAt(list, e.position) >= 0)
        const text = commands.text()
        commands.moveSlide(entry.position, next ? SlideText.slideAt(list, next.position) : list.length)
        if (commands.text() !== text)
            said(entry, "slide-move")
    }

    PMenuItem { objectName: "outlineSlideUp"; text: "Move up"; iconName: "chevronUp"; onTriggered: menu.runOn(menu.entry, "slide-up") }
    PMenuItem { objectName: "outlineSlideDown"; text: "Move down"; iconName: "chevronDown"; onTriggered: menu.runOn(menu.entry, "slide-down") }
    PMenuItem { objectName: "outlineSlideDuplicate"; text: "Duplicate"; iconName: "copy"; onTriggered: menu.runOn(menu.entry, "slide-duplicate") }
    PMenuSeparator {}
    PMenuItem { objectName: "outlineSlideDelete"; text: "Delete"; iconName: "trash"; onTriggered: menu.runOn(menu.entry, "slide-delete") }
}
