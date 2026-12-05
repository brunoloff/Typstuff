import QtQuick
import Typstuff

// Over the pages, what the mouse rests on: a handle in the margin beside the paragraph or list
// item under it, to drag it elsewhere (BlockHandle), and the citation, reference or footnote mark
// under it underlined, which a click opens the card of (CardMarks). It lies over the pages'
// mouse area (PageMouse), whose coordinates it shares, and takes no presses but the handle's.
Item {
    id: hover
    required property var mouse   // PageMouse
    required property ListView list
    required property var editor  // EditorPane
    required property var preview // PreviewPane, for the side
    readonly property alias cards: marks
    readonly property alias handle: grip // for the app's tests

    // Where the mouse rests, as a source place: {page, x, y} in points and {path, position}.
    property var place: null
    property var found: null
    function look() {
        const p = mouse.mapFromItem(null, hoverHandler.point.scenePosition)
        place = hoverHandler.hovered && !mouse.pressed ? mouse.placeAt(p.x, p.y) : null
        const f = place ? Workspace.carets.positionAt(place.page, place.x, place.y) : null
        // For the cards' marks and the paragraphs' handle: a language with either.
        found = f && f.path === editor.path && (editor.language.cards || editor.language.pageTyping) ? f : null
    }
    // The point of a page (in points) in this item's coordinates.
    function viewPoint(page, x, y) {
        const item = list.itemAtIndex(page)
        if (!item)
            return null
        const s = item.pageScale // qmllint disable missing-property
        return item.sheetItem.mapToItem(hover, x * s, y * s) // qmllint disable missing-property
    }
    function scaleOf(page) {
        const item = list.itemAtIndex(page)
        return item ? item.pageScale : 1 // qmllint disable missing-property
    }

    // Watched on the pages. list (its content), below this item: a HoverHandler here, over the pages, would keep
    // the hover from what lies on them (an error's wave, a step's marker, and their tooltips).
    HoverHandler { id: hoverHandler; parent: hover.list; onPointChanged: settle.restart(); onHoveredChanged: settle.restart() }
    // Asked a little after the mouse stops: each look reads the source and the pages' places.
    Timer { id: settle; interval: 60; onTriggered: hover.look() }
    Connections {
        target: hover.editor
        function onContentChanged() { settle.restart() }
    }

    CardMarks { id: marks; host: hover }
    BlockHandle { id: grip; host: hover }
}
