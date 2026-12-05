import QtQuick
import Typstuff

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
    PMenuItem { text: "Move line, item or section up"; iconName: "chevronUp"; shortcutText: "Alt+Up"; onTriggered: menu.action("move-up") }
    PMenuItem { text: "Move line, item or section down"; iconName: "chevronDown"; shortcutText: "Alt+Down"; onTriggered: menu.action("move-down") }
    PMenuItem { objectName: "commentItem"; text: "Comment or uncomment lines"; iconName: "code"; shortcutText: "Ctrl+/"; onTriggered: menu.action("comment") }
    PMenuItem { objectName: "slideUpItem"; text: "Move the slide up"; iconName: "chevronUp"; shortcutText: "Ctrl+Alt+Up"; onTriggered: menu.action("slide-up") }
    PMenuItem { text: "Move the slide down"; iconName: "chevronDown"; shortcutText: "Ctrl+Alt+Down"; onTriggered: menu.action("slide-down") }
    PMenuItem { text: "Parameters of the call"; iconName: "adjustmentsHorizontal"; shortcutText: "Ctrl+Space"; onTriggered: menu.action("parameters") }
    PMenuItem { objectName: "spellingNextItem"; text: "Next misspelt word"; iconName: "chevronDown"; shortcutText: "F7"; onTriggered: menu.action("spelling-next") }
    PMenuItem { text: "Previous misspelt word"; iconName: "chevronUp"; shortcutText: "Shift+F7"; onTriggered: menu.action("spelling-previous") }
    PMenuSeparator {}
    PMenuItem { text: "Find"; iconName: "search"; shortcutText: "Ctrl+F"; onTriggered: menu.action("find") }
    PMenuItem { text: "Replace"; iconName: "pencil"; shortcutText: "Ctrl+H"; onTriggered: menu.action("replace") }
    PMenuItem { text: "Search the project"; iconName: "files"; shortcutText: "Ctrl+Shift+F"; onTriggered: menu.action("search") }
    PMenuItem { objectName: "goToItem"; text: "Go to line (on the pages: page)…"; iconName: "hash"; shortcutText: "Ctrl+G"; onTriggered: menu.action("go-to") }
    PMenuItem { text: "Command palette: headings, labels, files, commands…"; iconName: "keyboard"; shortcutText: "Ctrl+K"; onTriggered: menu.action("palette") }
}
