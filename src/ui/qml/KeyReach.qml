pragma ComponentBehavior: Bound
import QtQuick
import Typstuff
import "ErrorSteps.js" as ErrorSteps

// The keys that reach across the window. F6 and Shift+F6 go round its areas: the rail, the side
// panel, the source and the pages. Alt and a menu's letter opens that menu of the top bar (Alt+F
// File, Alt+E Edit, Alt+V View, Alt+I Insert, Alt+S Session, Alt+H Help). F8 and Shift+F8 go to
// the next and the previous error or warning, except while a label's references are listed
// under the cursor, which F8 steps through instead; F7 and Shift+F7 to the next and the previous
// misspelt word (SourceSpelling), from either side. Ctrl+N and Ctrl+Q are the File menu's New
// file and Quit.
Item {
    id: keys
    required property var window   // Main: cursorSide, setCursorSide(), openFile(), currentFile
    required property var rail      // Rail
    required property var sidePanel // SidePanel
    required property var editor    // EditorPane
    required property var topBar    // TopBar
    property bool active: false

    // The areas F6 goes round, in order (the rail and panel while they show): their names.
    function areas() {
        return [rail.visible ? "rail" : "", sidePanel.visible ? "panel" : "", "source", "page"].filter(a => a !== "")
    }
    function within(item, ancestor) {
        for (let i = item; i; i = i.parent)
            if (i === ancestor)
                return true
        return false
    }
    // The area the keyboard is in now.
    function current() {
        const focused = keys.Window.activeFocusItem
        if (focused && within(focused, rail))
            return "rail"
        if (focused && within(focused, sidePanel))
            return "panel"
        return window.cursorSide
    }
    function cycle(direction) {
        const all = areas()
        const next = all[(all.indexOf(current()) + direction + all.length) % all.length]
        if (next === "rail")
            rail.takeKeys()
        else if (next === "panel")
            sidePanel.takeKeys()
        else if (next === window.cursorSide)
            editor.forceEditorFocus() // back from the rail or panel, to the side it left
        else
            window.setCursorSide(next)
    }
    function stepErrors(direction) {
        const d = ErrorSteps.next(Workspace.diagnostics, window.currentFile, editor.cursorPosition, direction)
        if (d)
            window.openFile(d.path, d.start)
    }

    Shortcut { context: Qt.ApplicationShortcut; sequences: [StandardKey.New]; enabled: keys.active; onActivated: keys.window.menuAction("new") }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+Q"; onActivated: keys.window.menuAction("quit") }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "F6"; enabled: keys.active; onActivated: keys.cycle(1) }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Shift+F6"; enabled: keys.active; onActivated: keys.cycle(-1) }
    Repeater {
        model: [["F", "file"], ["E", "edit"], ["V", "view"], ["I", "insert"], ["S", "session"], ["H", "help"]]
        delegate: Item {
            id: menuKey
            required property var modelData
            Shortcut { context: Qt.ApplicationShortcut; sequence: "Alt+" + menuKey.modelData[0]; enabled: keys.active; onActivated: keys.topBar.openMenu(menuKey.modelData[1]) }
        }
    }
    // While a label's references are listed, F8 is theirs (the source's keys take it).
    readonly property bool errorKeys: active && Workspace.diagnostics.length > 0 && !editor.navigation.references.opened
    Shortcut { context: Qt.ApplicationShortcut; sequence: "F8"; enabled: keys.errorKeys; onActivated: keys.stepErrors(1) }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Shift+F8"; enabled: keys.errorKeys; onActivated: keys.stepErrors(-1) }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "F7"; enabled: keys.active; onActivated: keys.window.menuAction("spelling-next") }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Shift+F7"; enabled: keys.active; onActivated: keys.window.menuAction("spelling-previous") }
}
