import QtQuick
import Typstuff

PMenu {
    id: menu
    signal action(string name)
    PMenuItem {
        objectName: "docsItem"
        text: Workspace.language.id === "latex" ? "LaTeX documentation" : "Typst documentation"
        iconName: "externalLink"
        onTriggered: menu.action("docs")
    }
    PMenuItem { objectName: "shortcutsItem"; text: "Keyboard shortcuts"; iconName: "keyboard"; onTriggered: menu.action("shortcuts") }
    // What the mouse does on the pages, which no menu or shortcut list shows otherwise.
    PMenu {
        objectName: "mouseHelp"
        title: "Mouse on the pages"
        iconName: "point"
        PMenuItem { text: "Select a word"; shortcutText: "Double-click" }
        PMenuItem { text: "Select a line (a bullet)"; shortcutText: "Triple-click" }
        PMenuItem { text: "Select a sentence"; shortcutText: "Alt+click" }
        PMenuItem { text: "Extend the selection"; shortcutText: "Shift+click" }
        PMenuItem { text: "Go to the place in the source"; shortcutText: "Ctrl+click" }
        PMenuItem { text: "A citation's, reference's or footnote's card"; shortcutText: "Click it again" }
        PMenuItem { text: "Move a paragraph"; shortcutText: "Drag its handle" }
        PMenuItem { text: "Edit a formula"; shortcutText: "Click it, or Enter" }
    }
    PMenuSeparator {}
    // Bug reports (docs/bug-reports.md), while the setting is on.
    PMenuItem { text: "Report a bug now"; iconName: "alertCircle"; visible: Workspace.settings.bugReports; height: visible ? implicitHeight : 0; enabled: !Workspace.bugs.recording && !Workspace.bugs.pending; onTriggered: Workspace.bugs.snapshot() }
    PMenuItem { text: "Show bug reports"; iconName: "folderOpen"; visible: Workspace.settings.bugReports; height: visible ? implicitHeight : 0; onTriggered: Workspace.bugs.showFolder() }
    PMenuItem { text: "About typstuff"; iconName: "infoCircle"; onTriggered: menu.action("about") }
}
