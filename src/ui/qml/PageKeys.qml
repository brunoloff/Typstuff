import QtQuick
import Typstuff
import "Tables.js" as Tables

// Keys on the pages that move as a word processor's: Tab and Shift+Tab in a table's cell go to
// the next or the previous cell, its text selected (typing replaces it), Tab in the last cell
// adding a row; Esc in a footnote's text goes back to the text after its mark; Enter in an
// equation the arrows reached opens its source in the dock (the lens: PageLens), and at a
// display equation's end makes the new paragraph after its label, never between the two.
QtObject {
    required property var editor // EditorPane
    signal equationWanted()

    // Esc and Enter on the pages, the cursor not selecting: true when the key was taken.
    function key(event) {
        if (event.key === Qt.Key_Escape)
            return leaveNote()
        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && event.modifiers === Qt.NoModifier
                && Workspace.carets.equationAt(editor.path, editor.cursorPosition).start !== undefined) {
            equationWanted()
            return true
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            pastLabel()
        return false
    }
    // At a display equation's end, the cursor after its label (`$ ... $ <eq:x>`), if it has one.
    function pastLabel() {
        const at = editor.cursorPosition
        const equation = at > 0 ? Workspace.carets.equationAt(editor.path, at - 1) : {}
        if (!equation.block || equation.end !== at)
            return
        // LaTeX's \label is inside its environment: past \end, Enter is after it already.
        const label = /^[ \t]*<[\w\-.:]+>/.exec(editor.textRange(at, at + 200))
        if (label)
            editor.setCursor(at + label[0].length)
    }

    // True when the key was a table's (the cursor is in a cell of a #table).
    function tableStep(direction) {
        if (editor.language.id !== "typst") // Typst's tables, which LaTeX's are not (yet)
            return false
        const at = editor.cursorPosition
        const found = editor.source.inspect(at)
        const table = (found.calls || []).find(c => c.name === "table")
        if (!table)
            return false
        const textOf = (a, b) => editor.textRange(a, b)
        const model = Tables.read(table, textOf)
        const cell = Tables.cellAt(model, at)
        if (!cell)
            return false
        const all = Tables.cells(model)
        const next = all[all.indexOf(cell) + direction]
        if (next) {
            const body = Tables.bodyRange(next, textOf)
            editor.select(body.start, body.end)
        } else if (direction > 0) {
            Tables.insertRow(model, cell, true)
            const written = Tables.write(model, model.focus, Tables.indentAt(textOf, table.range.start))
            editor.replaceRange(table.callee.start, table.range.end, written.text)
            editor.setCursor(table.callee.start + written.focus)
        }
        return true
    }

    // True when the cursor was in a footnote's text (it is now just after the footnote).
    function leaveNote() {
        const found = editor.source.inspect(editor.cursorPosition)
        const note = (found.calls || []).find(c => c.name === "footnote" || c.name === "\\footnote")
        if (!note)
            return false
        editor.setCursor(note.range.end)
        return true
    }
}
