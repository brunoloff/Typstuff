import QtQuick
import PeerType
import "InsertTexts.js" as InsertTexts

// Insert: an article's parts (theorems, a proof, a numbered equation, citations and
// references, a bibliography entry), a speaker note and new slides, as the palette's Insert
// section. In a deck (a slide in the outline) the slides' come first, the article's after a line.
PMenu {
    id: menu
    signal action(string name)
    readonly property bool deck: Workspace.outline.some(e => e.slide)
    onDeckChanged: fill()
    Component.onCompleted: fill()

    // The items made again in the order for the project as it is.
    function fill() {
        while (count > 0)
            takeItem(0).destroy()
        for (const entry of InsertTexts.ordered(deck))
            addItem(entry.separator ? separatorMaker.createObject(null) : itemMaker.createObject(null, { entry: entry }))
    }
    readonly property Component itemMaker: Component {
        PMenuItem {
            required property var entry
            text: entry.text
            iconName: entry.icon
            onTriggered: menu.action(entry.action)
        }
    }
    readonly property Component separatorMaker: Component { PMenuSeparator {} }
}
