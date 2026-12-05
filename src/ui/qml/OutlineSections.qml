import QtQuick
import Typstuff
import "SectionMoves.js" as SectionMoves

// The outline's headings (in an article; a deck's are slides, OutlineSlides) as sections to
// rearrange: a right click's menu (Go to, Move section up, Move section down) and a row dropped
// on another (the section moved among its siblings, SectionMoves.js), each one edit said in a
// toast with Undo. In another file than the open one, the file opens first.
PMenu {
    id: menu
    required property var editor // EditorPane
    signal placeChosen(string path, int position)
    property var entry: null // the outline entry the menu is for

    function isSection(entry) {
        return entry !== null && entry !== undefined && entry.kind === "heading" && !entry.slide
               && Workspace.languageOf(entry.path).sectionMoves
    }
    function isFor(entry) {
        return visible && menu.entry !== null && entry.path === menu.entry.path && entry.position === menu.entry.position
    }
    function openFor(entry, item, x, y) {
        if (!isSection(entry))
            return false
        menu.entry = entry
        popup(item, x, y)
        return true
    }
    // The section of entry moved one sibling up (-1) or down (1), its file open first.
    function moveOn(entry, direction) {
        const language = Workspace.languageOf(entry.path).id
        const run = () => apply(entry.text, SectionMoves.move(text(), entry.position, entry.position, direction, language), entry.position)
        if (entry.path === editor.path) {
            run()
            return
        }
        placeChosen(entry.path, entry.position)
        Qt.callLater(run)
    }
    // The section of row `from` dropped on row `at` (the number of rows: past the last one):
    // moved to before the first sibling heading from that row on, in the open file.
    function drop(rows, from, at) {
        const entry = rows[from]
        if (!isSection(entry) || entry.path !== editor.path || at === from)
            return
        const next = rows.slice(at).find(e => e.path === editor.path)
        const t = text()
        const edit = SectionMoves.moveBefore(t, entry.position, next ? next.position : t.length, Workspace.languageOf(entry.path).id)
        if (edit) // dropped where it is, or out of its parent: it stays, as a slide does
            apply(entry.text, edit, entry.position)
    }
    function text() { return editor.textRange(0, editor.length) }
    // The edit made, the cursor on the moved heading, said with Undo; nothing moved, said too.
    function apply(title, edit, position) {
        const short = title.length > 32 ? title.slice(0, 31) + "…" : title
        const pane = editor // the toast's Undo outlives the menu's entry
        if (!edit) {
            pane.showToast("The section “" + short + "” cannot move further that way")
            return
        }
        pane.replaceRange(edit.from, edit.to, edit.text)
        pane.setCursor(position + edit.shift)
        pane.forceEditorFocus()
        pane.showToast("Moved section “" + short + "”", [{ text: "Undo", run: () => pane.undo() }])
    }

    PMenuItem { objectName: "outlineSectionGo"; text: "Go to"; iconName: "arrowRight"
                onTriggered: menu.placeChosen(menu.entry.path, menu.entry.position) }
    PMenuSeparator {}
    PMenuItem { objectName: "outlineSectionUp"; text: "Move section up"; iconName: "chevronUp"; onTriggered: menu.moveOn(menu.entry, -1) }
    PMenuItem { objectName: "outlineSectionDown"; text: "Move section down"; iconName: "chevronDown"; onTriggered: menu.moveOn(menu.entry, 1) }
}
