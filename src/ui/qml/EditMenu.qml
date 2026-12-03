import QtQuick
import PeerType

PMenu {
    id: menu
    signal action(string name)
    PMenuItem { text: "Undo"; iconName: "arrowBackUp"; shortcutText: "Ctrl+Z"; onTriggered: menu.action("undo") }
    PMenuItem { text: "Redo"; iconName: "arrowForwardUp"; shortcutText: "Ctrl+Shift+Z"; onTriggered: menu.action("redo") }
    PMenuSeparator {}
    PMenuItem { text: "Cut"; iconName: "cut"; shortcutText: "Ctrl+X"; onTriggered: menu.action("cut") }
    PMenuItem { text: "Copy"; iconName: "copy"; shortcutText: "Ctrl+C"; onTriggered: menu.action("copy") }
    PMenuItem { text: "Paste"; iconName: "clipboard"; shortcutText: "Ctrl+V"; onTriggered: menu.action("paste") }
    PMenuSeparator {}
    PMenuItem { text: "Move line or item up"; iconName: "chevronUp"; shortcutText: "Alt+Up"; onTriggered: menu.action("move-up") }
    PMenuItem { text: "Move line or item down"; iconName: "chevronDown"; shortcutText: "Alt+Down"; onTriggered: menu.action("move-down") }
    PMenuItem { text: "Parameters of the call"; iconName: "adjustmentsHorizontal"; shortcutText: "Ctrl+Space"; onTriggered: menu.action("parameters") }
    PMenuSeparator {}
    PMenuItem { text: "Find"; iconName: "search"; shortcutText: "Ctrl+F"; onTriggered: menu.action("find") }
    PMenuItem { text: "Replace"; iconName: "pencil"; shortcutText: "Ctrl+H"; onTriggered: menu.action("replace") }
    PMenuItem { text: "Search the project"; iconName: "files"; shortcutText: "Ctrl+Shift+F"; onTriggered: menu.action("search") }
    PMenuItem { objectName: "goToItem"; text: "Go to line (on the pages: page)…"; iconName: "hash"; shortcutText: "Ctrl+G"; onTriggered: menu.action("go-to") }
    PMenuItem { text: "Command palette: headings, labels, files, commands…"; iconName: "keyboard"; shortcutText: "Ctrl+K"; onTriggered: menu.action("palette") }
}
