import QtQuick
import Typstuff
import "InsertTexts.js" as InsertTexts

// Insert: an article's parts (theorems, a proof, a numbered equation, citations and
// references, a bibliography entry), and in a deck (a slide in the outline) new slides and a
// speaker note first, the article's after a line, as the palette's Insert section.
PMenu {
    id: menu
    signal action(string name)
    readonly property bool deck: Workspace.outline.some(e => e.slide)
    readonly property string language: Workspace.language.id
    // The order for a deck or an article, made again only while the menu is closed: an item
    // destroyed under the mouse (the outline read again as a save compiles) would do nothing.
    property bool stale: false
    onDeckChanged: visible ? stale = true : fill()
    onLanguageChanged: visible ? stale = true : fill()
    onClosed: if (stale) fill()
    Component.onCompleted: fill()

    // The items made again in the order for the project as it is. They belong to the menu's list
    // of rows: made without a parent, the garbage collector could take them while the menu shows
    // (an empty menu, a click on nothing); made with the menu (no item) as theirs, they were
    // items outside any scene until added.
    function fill() {
        stale = false
        while (count > 0)
            takeItem(0).destroy()
        for (const entry of InsertTexts.ordered(deck, language))
            addItem(entry.separator ? separatorMaker.createObject(contentItem) : itemMaker.createObject(contentItem, { entry: entry }))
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
