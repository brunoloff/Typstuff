import QtQuick
import Typstuff
import "BlockMoves.js" as BlockMoves

// A handle in the pages' left margin beside the paragraph or list item under the mouse: dragged
// up or down, a line shows where the block will go, and dropped on another block it moves there
// (after it going down, before it going up), one edit and one step to undo (BlockMoves.js, by
// Alt+Up / Alt+Down's steps: never out of its slide, never merging paragraphs).
Item {
    id: handle
    required property var host // PageHover
    anchors.fill: parent

    // The block beside which the handle shows: {from, to} and where its first line shows
    // ({page, x, top, height} in points); kept while the handle is dragged.
    property var block: null
    property var target: null // while dragging: the block it goes to, {from, to, page, top}
    readonly property bool dragging: drag.pressed
    readonly property bool shown: block !== null && (dragging || host.found !== null || drag.containsMouse)

    function text() { return host.editor.textRange(0, host.editor.length) }
    // The first text of the block (past a list item's marker), and its line on the pages.
    function placed(b) {
        const t = text()
        const marker = /^\s*([-+]|\d+\.|\\item(\[[^\]\n]*\])?)?\s*/.exec(t.slice(b.from, b.to))
        const c = Workspace.carets.caretAt(host.editor.path, b.from + marker[0].length)
        if (c.page === undefined)
            return null
        const left = Workspace.carets.areasOf(host.editor.path, b.from, b.to).filter(a => a.page === c.page)
        const x = left.length > 0 ? Math.min(...left.map(a => a.x)) : c.x
        return Object.assign({}, b, { page: c.page, x: x, top: c.top, height: c.height })
    }
    Connections {
        target: handle.host
        function onFoundChanged() {
            if (handle.dragging || drag.containsMouse || !handle.host.found)
                return
            const b = BlockMoves.blockAt(handle.text(), handle.host.found.position, handle.host.editor.language.id)
            handle.block = b ? handle.placed(b) : null
        }
    }
    // An edit moves the blocks: the handle waits for the mouse to say where it is again.
    Connections {
        target: handle.host.editor
        function onContentChanged() { if (!handle.dragging) handle.block = null }
    }

    // While dragging: the block under the pointer, and the edge it will go to.
    function aim(x, y) {
        const p = host.mouse.mapFromItem(grip, x, y)
        const found = host.mouse.sourceAt(p.x + 30, p.y)
        const b = found && found.path === host.editor.path ? BlockMoves.blockAt(text(), found.position, host.editor.language.id) : null
        if (!b || b.from === block.from) {
            target = null
            return
        }
        const down = b.from > block.from
        const edge = Workspace.carets.caretAt(host.editor.path, down ? b.to : b.from)
        target = edge.page === undefined ? null
               : Object.assign({}, b, { page: edge.page, top: down ? edge.top + edge.height + 2 : edge.top - 2 })
    }
    function drop() {
        const t = text()
        const edit = target ? BlockMoves.moveTo(t, block, target.from, host.editor.language.id) : null
        target = null
        if (!edit)
            return
        const editor = host.editor
        editor.replaceRange(edit.from, edit.to, edit.text)
        editor.setCursor(block.from + edit.shift)
        host.preview.sideRequested("page")
        editor.forceEditorFocus()
        block = null
    }

    readonly property point at: {
        host.list.contentY // moves with the pages
        host.list.contentX
        return block ? host.viewPoint(block.page, block.x, block.top) ?? Qt.point(-100, -100) : Qt.point(-100, -100)
    }
    // The page's left edge, in the same coordinates.
    readonly property real edge: {
        host.list.contentX // moves with the pages
        const p = block ? host.viewPoint(block.page, 0, block.top) : null
        return p ? p.x : 0
    }
    Rectangle {
        id: grip
        objectName: "blockHandle"
        visible: handle.shown
        // Inside the page, never over the steps' marks just outside its edge.
        x: Math.max(2, handle.edge + 2, handle.at.x - width - 8)
        y: handle.at.y + (handle.block ? handle.block.height * handle.host.scaleOf(handle.block.page) / 2 : 0) - height / 2
        width: 16
        height: 22
        radius: 4
        color: drag.containsMouse || drag.pressed ? Theme.neutral : "transparent"
        Icon { anchors.centerIn: parent; name: "menu2"; size: 14; color: drag.containsMouse || drag.pressed ? Theme.ink : Theme.faint }
        MouseArea {
            id: drag
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPositionChanged: mouse => { if (pressed) handle.aim(mouse.x, mouse.y) }
            onReleased: handle.drop()
        }
    }
    // Where the block will go.
    Rectangle {
        objectName: "blockDropLine"
        readonly property point at: {
            handle.host.list.contentY
            return handle.target ? handle.host.viewPoint(handle.target.page, 0, handle.target.top) ?? Qt.point(0, -100) : Qt.point(0, -100)
        }
        visible: handle.dragging && handle.target !== null
        x: grip.x + grip.width
        y: at.y - 1
        width: Math.max(40, handle.width * 0.6)
        height: 2
        color: Theme.accent
    }
}
