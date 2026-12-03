import QtQuick

// The finding keys: Ctrl+F finds in the file, Ctrl+H replaces in it, Ctrl+Shift+F searches the
// project; F3 and Shift+F3 go to the next match and the one before, from the text too: the find
// bar's while it is open (or the project search is not in view), else the project search's.
// Ctrl+G in the source goes to a line (GoToLine).
Item {
    id: keys
    required property var findBar     // FindBar
    required property var searchPanel // SearchPanel
    property bool active: false
    signal action(string name) // "find", "replace" or "search", as the menus send them
    readonly property GoToLine goToLine: GoToLine { editor: keys.findBar.editor }

    function step(direction) {
        const project = searchPanel.visible && searchPanel.hits.length > 0
        if (findBar.opened || !project && findBar.findField.text !== "") {
            if (!findBar.opened)
                findBar.open(false)
            findBar.step(direction)
        } else if (searchPanel.hits.length > 0) {
            searchPanel.step(direction, false)
        }
    }

    Shortcut { context: Qt.ApplicationShortcut; sequences: [StandardKey.Find]; enabled: keys.active; onActivated: keys.action("find") }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+H"; enabled: keys.active; onActivated: keys.action("replace") }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+Shift+F"; enabled: keys.active; onActivated: keys.action("search") }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "F3"; enabled: keys.active; onActivated: keys.step(1) }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Shift+F3"; enabled: keys.active; onActivated: keys.step(-1) }
}
