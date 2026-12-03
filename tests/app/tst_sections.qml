import QtQuick
import QtTest
import PeerType

// ED-31, NV-20: an article's sections moved whole: Alt+Up and Alt+Down on a heading's line (in
// the source and on the pages), and the outline's right click (Go to, Move section up or down)
// and drag, among the section's siblings, one step to undo, said with Undo.
AppCase {
    name: "Sections"

    readonly property string doc: "#set heading(numbering: \"1.\")\n\n= Alpha\n\nAlpha text.\n\n== Alpha one\n\nSub text.\n\n"
        + "= Beta\n\nBeta text.\n\n= Gamma\n\nGamma text.\n"

    function initTestCase() { openProject({ "main.typ": doc }) }
    function init() {
        setText(doc, 0)
        toSource()
        tryVerify(() => Workspace.outline.some(e => e.text === "Gamma"), 3000)
    }
    function headings() { return text().split("\n").filter(l => l.startsWith("=")) }
    function entry(title) { return Workspace.outline.find(e => e.kind === "heading" && e.text === title) }
    function toast() { return findChild(editor, "toast") }

    function test_alt_down_on_a_heading_moves_its_section() {
        place(at("= Alpha", 3))
        press(Qt.Key_Down, Qt.AltModifier)
        verify(text().indexOf("= Beta\n\nBeta text.\n\n= Alpha\n\nAlpha text.\n\n== Alpha one\n\nSub text.\n\n= Gamma") > 0,
               "with its text and subsection: " + JSON.stringify(text()))
        cursorIs(at("= Alpha", 3), "the cursor went with the heading")
        press(Qt.Key_Z, Qt.ControlModifier)
        compare(text(), doc, "one step to undo")
    }
    function test_a_section_stays_in_its_parent() {
        place(at("== Alpha one"))
        press(Qt.Key_Up, Qt.AltModifier)
        compare(text(), doc, "the parent's heading above: nothing moves")
        press(Qt.Key_Down, Qt.AltModifier)
        compare(text(), doc, "the parent's next sibling below: nothing moves")
        place(at("Beta text"))
        press(Qt.Key_Up, Qt.AltModifier)
        verify(text().indexOf("Sub text.\n\nBeta text.\n\n= Beta\n") > 0, "a paragraph keeps the line rules: " + JSON.stringify(text()))
    }
    function test_on_the_pages_too() {
        toPage()
        place(at("Gamma", 2))
        press(Qt.Key_Up, Qt.AltModifier)
        compare(headings(), ["= Alpha", "== Alpha one", "= Gamma", "= Beta"])
        toSource()
    }
    function test_outline_menu_moves_a_section() {
        win.showPanel("outline")
        const menu = win.sidePanelItem.outlinePanel.sectionMenu
        verify(menu.isSection(entry("Beta")))
        verify(!menu.isSection(Workspace.outline.find(e => e.kind !== "heading") ?? { kind: "label" }), "only headings")
        verify(menu.openFor(entry("Beta"), win.sidePanelItem.outlinePanel, 10, 10))
        tryVerify(() => menu.opened, 2000)
        findChild(menu, "outlineSectionUp").triggered()
        compare(headings(), ["= Beta", "= Alpha", "== Alpha one", "= Gamma"])
        compare(toast().text, "Moved section “Beta”")
        compare(toast().actions[0].text, "Undo")
        toast().actions[0].run()
        compare(text(), doc, "Undo in the toast")
        menu.moveOn(entry("Alpha one"), -1)
        compare(text(), doc, "not out of its parent")
        verify(toast().text.indexOf("cannot move") > 0, toast().text)
        win.showPanel("files")
    }
    function test_outline_drag_moves_a_section() {
        win.showPanel("outline")
        const rows = findChild(win.sidePanelItem.outlinePanel, "outlineRows")
        tryVerify(() => rows.count >= 4, 3000)
        const from = rows.model.findIndex(e => e.text === "Alpha")
        const first = rows.itemAtIndex(from)
        const end = (rows.count - from) * 27 + 10 // past the last row
        mousePress(first, 20, 13)
        for (let y = 13; y <= end; y += 6)
            mouseMove(first, 20, y)
        mouseRelease(first, 20, end)
        settle()
        compare(headings(), ["= Beta", "= Gamma", "= Alpha", "== Alpha one"], "dragged past the last row")
        win.showPanel("files")
    }
    // LY-25: a row's tip (its whole title) shows on hover, not when a menu closing leaves the
    // mouse on the row (View → … clicked over the outline): there it stayed while the user typed.
    function test_no_outline_tip_from_a_menu_closing() {
        setText(doc.replace("= Gamma", "= Gamma is a title far too long to fit in the outline's narrow rows"), 0)
        win.showPanel("outline")
        const rows = findChild(win.sidePanelItem.outlinePanel, "outlineRows")
        tryVerify(() => rows.model.some(e => e.text.startsWith("Gamma is")), 3000)
        const row = rows.itemAtIndex(rows.model.findIndex(e => e.text.startsWith("Gamma is")))
        const tip = findChild(row, "outlineTip")
        mouseMove(win.contentItem, 5, win.height - 5)
        keyClick(Qt.Key_V, Qt.AltModifier)
        const view = findChild(win, "menu:View").menu
        tryVerify(() => view.opened, 2000, "the View menu")
        mouseMove(row, 40, 10)
        keyClick(Qt.Key_Escape)
        tryVerify(() => !view.visible, 2000)
        mouseMove(row, 40, 10) // the hover given back where the mouse is
        wait(900) // longer than the tip's delay
        verify(!tip.visible, "no tip from the menu closing")
        mouseMove(win.contentItem, 5, win.height - 5)
        mouseMove(row, 40, 10)
        tryVerify(() => tip.visible, 3000, "the whole title on a real hover")
        mouseMove(win.contentItem, 10, win.height - 10)
        win.showPanel("files")
    }
}
