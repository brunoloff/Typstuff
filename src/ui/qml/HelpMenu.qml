import QtQuick
import PeerType

PMenu {
    id: menu
    signal action(string name)
    PMenuItem { text: "Typst documentation"; iconName: "externalLink"; onTriggered: menu.action("docs") }
    PMenuItem { text: "Keyboard shortcuts"; iconName: "keyboard"; shortcutText: "Ctrl+K"; onTriggered: menu.action("palette") }
    PMenuSeparator {}
    // Bug reports (docs/bug-reports.md), while the setting is on.
    PMenuItem { text: "Report a bug now"; iconName: "alertCircle"; visible: Workspace.settings.bugReports; height: visible ? implicitHeight : 0; enabled: !Workspace.bugs.recording && !Workspace.bugs.pending; onTriggered: Workspace.bugs.snapshot() }
    PMenuItem { text: "Show bug reports"; iconName: "folderOpen"; visible: Workspace.settings.bugReports; height: visible ? implicitHeight : 0; onTriggered: Workspace.bugs.showFolder() }
    PMenuItem { text: "About PeerType"; iconName: "infoCircle"; onTriggered: menu.action("about") }
}
