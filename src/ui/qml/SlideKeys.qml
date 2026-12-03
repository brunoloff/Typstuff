import QtQuick
import Typstuff

// Ctrl+Alt+Up and Ctrl+Alt+Down: the slide at the cursor moved up or down past the one before or
// after it (SlideCommands, as the dock's buttons and the Edit menu), from either side. Alt+Up and
// Alt+Down move lines, items and sections; Alt+Shift+Up and Down step the dock.
Item {
    id: keys
    required property var editor // EditorPane
    property bool active: false
    readonly property SlideCommands commands: SlideCommands { editor: keys.editor }

    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+Alt+Up"; enabled: keys.active; onActivated: keys.commands.run("slide-up") }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+Alt+Down"; enabled: keys.active; onActivated: keys.commands.run("slide-down") }
}
