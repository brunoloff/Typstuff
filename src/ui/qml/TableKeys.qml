import QtQuick
import "Tables.js" as Tables

// Tab and Shift+Tab in a table's cell on the pages, as in a word processor: the next or the
// previous cell, its text selected (typing replaces it); Tab in the last cell adds a row and
// goes to its first cell.
QtObject {
    required property var editor // EditorPane

    // True when the key was a table's (the cursor is in a cell of a #table).
    function step(direction) {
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
}
