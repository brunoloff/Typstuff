import QtQuick
import PeerType
import "InsertTexts.js" as InsertTexts

// Insert: an article's parts (theorems, a proof, a numbered equation, citations and
// references, a bibliography entry) and a speaker note, as the palette's Insert section.
PMenu {
    id: menu
    signal action(string name)
    Instantiator {
        model: InsertTexts.items
        delegate: PMenuItem {
            required property var modelData
            text: modelData.text
            iconName: modelData.icon
            onTriggered: menu.action(modelData.action)
        }
        onObjectAdded: (index, item) => menu.insertItem(index, item)
        onObjectRemoved: (index, item) => menu.removeItem(item)
    }
}
