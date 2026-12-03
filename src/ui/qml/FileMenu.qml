import QtQuick
import Typstuff

PMenu {
    id: menu
    signal action(string name)
    PMenuItem { text: "Open project…"; iconName: "folderOpen"; shortcutText: "Ctrl+O"; onTriggered: menu.action("open") }
    PMenuItem { text: "Clone repository…"; iconName: "download"; onTriggered: menu.action("clone") }
    PMenu {
        id: recentMenu
        title: "Open recent"
        iconName: "history"
        Instantiator {
            model: Workspace.recents
            delegate: PMenuItem {
                required property var modelData
                text: modelData.name
                iconName: "fileText"
                onTriggered: Workspace.openFolder(modelData.path)
            }
            onObjectAdded: (index, object) => recentMenu.insertItem(index, object)
            onObjectRemoved: (index, object) => recentMenu.removeItem(object)
        }
    }
    PMenuSeparator {}
    PMenuItem { text: "New file"; iconName: "filePlus"; shortcutText: "Ctrl+N"; onTriggered: menu.action("new") }
    PMenuItem { text: "Save and push"; iconName: "cloudUpload"; shortcutText: "Ctrl+S"; onTriggered: menu.action("push") }
    PMenuItem { text: "Export PDF…"; iconName: "fileTypePdf"; shortcutText: "Ctrl+E"; onTriggered: menu.action("pdf") }
    PMenuSeparator {}
    PMenuItem { text: "Settings"; iconName: "settings"; shortcutText: "Ctrl+,"; onTriggered: menu.action("settings") }
    PMenuSeparator {}
    // Away from the everyday items, by Quit; it asks first when edits would stay uncommitted.
    PMenuItem { objectName: "closeProjectItem"; text: "Close project"; iconName: "x"; enabled: Workspace.isOpen; onTriggered: menu.action("close") }
    PMenuItem { text: "Quit"; iconName: "logout"; shortcutText: "Ctrl+Q"; onTriggered: menu.action("quit") }
}
