import QtQuick
import Typstuff

// A click on text that a function from another file draws (a cetz drawing's label, made in
// figures.typ): the cursor stays in the file being edited, at the call that draws it, rather
// than going to that text in the other file (Typst's own jump, which changed files without
// warning). The dock then offers the definition, while the cursor stays at the call.
QtObject {
    id: clicks
    required property var editor // EditorPane
    // {path (the file edited), position, name, definitionPath, definitionPosition}, or null.
    property var offer: null

    // True when the click was on such a drawing (the cursor is now at its call).
    function take(page, x, y) {
        const found = Workspace.drawingAt(page, x, y, editor.path)
        if (found.position === undefined)
            return false
        // A drawing with its definition in another file offers to go there (a LaTeX image has none).
        offer = found.definitionPath ? Object.assign({ path: editor.path }, found) : null
        editor.setCursor(found.position)
        return true
    }
    function goToDefinition() {
        const to = offer
        offer = null
        if (to)
            Workspace.jumpTo(to.definitionPath, to.definitionPosition) // as to any definition
    }
    // The offer holds while the cursor stays where the click put it.
    readonly property Connections follow: Connections {
        target: clicks.editor
        function onCursorPositionChanged() {
            if (clicks.offer && clicks.editor.cursorPosition !== clicks.offer.position)
                clicks.offer = null
        }
        function onPathChanged() { clicks.offer = null }
    }
}
