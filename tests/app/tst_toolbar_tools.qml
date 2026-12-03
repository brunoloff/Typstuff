import QtQuick
import QtQuick.Controls
import QtTest
import Typstuff

// FM-08, FM-10, FM-14, FM-16: the toolbar's list buttons (tight lists, the one-time hint), the
// link tool's popover and the table tool's size grid (each on its card, under its button).
AppCase {
    name: "ToolbarTools"

    readonly property string doc: "= Tools\n\nPlain words here.\n\nAnother one.\n\nThird one.\n\nLast.\n"
    readonly property var bar: win ? findChild(win.contentItem, "formatBar") : null

    function initTestCase() { openProject({ "main.typ": doc }) }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        setText(doc, doc.indexOf("Plain"))
        toSource()
    }
    function button(name) {
        const b = findChild(bar, name)
        verify(b !== null, name)
        return b
    }
    function click(name) {
        mouseClick(button(name))
        settle()
    }

    // LY-25: a button's tip goes when a menu opens (by its key, the mouse still on the button):
    // it stayed over the menu bar while the menu was in use.
    function test_a_tip_goes_when_a_menu_opens() {
        const strike = button("strikeButton")
        mouseMove(win.contentItem, 5, win.height - 5)
        mouseMove(strike, 10, 10)
        tryVerify(() => strike.ToolTip.visible && strike.ToolTip.toolTip.opened, 3000, "the tip shows")
        keyClick(Qt.Key_I, Qt.AltModifier)
        const menu = findChild(win, "insertMenu")
        tryVerify(() => menu.opened, 2000, "the Insert menu")
        tryVerify(() => !strike.ToolTip.toolTip.visible, 1000, "the tip gone")
        keyClick(Qt.Key_Escape)
        tryVerify(() => !menu.opened, 2000)
        wait(900) // longer than the tip's delay
        verify(!strike.ToolTip.toolTip.visible, "not back once the menu closed, the mouse still there")
        mouseMove(win.contentItem, 5, win.height - 5)
        mouseMove(strike, 10, 10)
        tryVerify(() => strike.ToolTip.toolTip.opened, 3000, "back when the mouse comes back")
        mouseMove(win.contentItem, 5, win.height - 5)
    }
    // FM-08: paragraphs made a list make a tight one; taken off, paragraphs again.
    function test_a_tight_list_from_paragraphs() {
        editor.select(at("Plain"), after("Third one."))
        settle(50)
        click("bulletButton")
        verify(text().indexOf("- Plain words here.\n- Another one.\n- Third one.\n\nLast.") >= 0, JSON.stringify(text()))
        editor.select(at("- Plain"), after("Third one."))
        settle(50)
        click("bulletButton")
        compare(text(), doc, "back to paragraphs")
    }
    // FM-16: the hint after the first list, once.
    function test_the_list_hint_shows_once() {
        Workspace.settings.listHintShown = false
        const hint = findChild(bar, "listHint")
        click("bulletButton")
        verify(text().indexOf("- Plain words here.") >= 0)
        tryVerify(() => hint.opened, 2000, "the hint shows")
        verify(Workspace.settings.listHintShown, "remembered")
        hint.close()
        editor.undo()
        settle()
        place(at("Another"))
        click("bulletButton")
        settle(200)
        verify(!hint.opened, "not a second time")
    }
    function test_no_hint_in_a_list_already() {
        Workspace.settings.listHintShown = false
        setText("- One\n- Two\n", 3)
        click("bulletButton")
        verify(text().indexOf("One") >= 0 && text().indexOf("- One") < 0, "taken off")
        verify(!findChild(bar, "listHint").opened, "no hint for taking a list off")
        verify(!Workspace.settings.listHintShown)
        Workspace.settings.listHintShown = true
    }

    // FM-10: the link tool asks the address and the text; Tab goes between them.
    function test_link_popover() {
        editor.select(at("words"), after("words"))
        settle(50)
        click("linkButton")
        const popover = findChild(bar, "linkPopover")
        tryVerify(() => popover.opened, 2000)
        const address = findChild(popover.contentItem, "linkAddress")
        const shown = findChild(popover.contentItem, "linkText")
        tryVerify(() => address.activeFocus, 2000, "the address first")
        compare(shown.text, "words", "the selection is the text")
        typeRaw("example.org")
        keyClick(Qt.Key_Tab)
        verify(shown.activeFocus, "Tab goes to the text")
        keyClick(Qt.Key_Return)
        settle()
        verify(!popover.opened)
        verify(text().indexOf("Plain #link(\"https://example.org\")[words] here.") >= 0, JSON.stringify(text()))
    }
    function test_link_needs_an_address() {
        click("linkButton")
        const popover = findChild(bar, "linkPopover")
        tryVerify(() => popover.opened, 2000)
        keyClick(Qt.Key_Return)
        settle(100)
        verify(popover.opened, "nothing to link to: it stays")
        compare(text(), doc)
        keyClick(Qt.Key_Escape)
        tryVerify(() => !popover.opened, 2000)
        compare(text(), doc)
    }

    // FM-14: the table's size from the grid (the mouse, or the arrows and Enter).
    function test_table_grid() {
        place(after("Another one."))
        click("tableButton")
        const grid = findChild(bar, "tableGrid")
        tryVerify(() => grid.opened, 2000)
        const size = findChild(grid.contentItem, "tableSize")
        compare(size.text, "2 columns × 2 rows", "columns first, each named")
        keyClick(Qt.Key_Right)
        keyClick(Qt.Key_Down)
        compare(grid.rows, 3)
        compare(grid.columns, 3)
        compare(size.text, "3 columns × 3 rows")
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("#table(\n  columns: 3,\n  [], [], [],\n  [], [], [],\n  [], [], [],\n)") >= 0, JSON.stringify(text()))
        compare(text().slice(cursor() - 1, cursor() + 1), "[]", "the cursor in the first cell")
    }
    // FM-14: the mouse over the cell of the third column and the fourth row picks 3 × 4, said
    // columns first; the numbers along the edges pick nothing.
    function test_table_grid_by_the_mouse() {
        click("tableButton")
        const grid = findChild(bar, "tableGrid")
        tryVerify(() => grid.opened, 2000)
        const cellAt = (row, column) => [14 + 3 + (column - 1) * 25 + 11, 14 + 3 + (row - 1) * 25 + 11]
        mouseMove(grid.contentItem, ...cellAt(4, 3))
        tryCompare(findChild(grid.contentItem, "tableSize"), "text", "3 columns × 4 rows", 2000)
        mouseMove(grid.contentItem, 7, cellAt(6, 1)[1]) // the rows' numbers
        compare(grid.rows, 4, "an edge's number picks nothing")
        keyClick(Qt.Key_Escape)
        tryVerify(() => !grid.opened, 2000)
    }
    function test_table_grid_stays_in_bounds() {
        click("tableButton")
        const grid = findChild(bar, "tableGrid")
        tryVerify(() => grid.opened, 2000)
        grid.choose(0, 40)
        compare(grid.rows, 1)
        compare(grid.columns, grid.maxColumns)
        compare(findChild(grid.contentItem, "tableSize").text, grid.maxColumns + " columns × 1 row", "one row, singular")
        keyClick(Qt.Key_Escape)
        tryVerify(() => !grid.opened, 2000)
        compare(text(), doc, "Esc inserts nothing")
    }

    // FM-10, FM-14: the link popover and the size grid are drawn on a card of their size (not
    // see-through), under their button.
    function test_popovers_have_a_card_under_their_button_data() {
        return [{ tag: "link", button: "linkButton", popup: "linkPopover" },
                { tag: "table", button: "tableButton", popup: "tableGrid" }]
    }
    function test_popovers_have_a_card_under_their_button(data) {
        click(data.button)
        const popup = findChild(bar, data.popup)
        tryVerify(() => popup.opened, 2000)
        verify(popup.height >= popup.contentItem.implicitHeight && popup.width >= popup.contentItem.implicitWidth,
               "as big as what it holds: " + popup.width + "×" + popup.height)
        compare(popup.background.height, popup.height, "its card fills it")
        const under = button(data.button).mapToItem(null, 0, button(data.button).height)
        const top = popup.contentItem.mapToItem(null, 0, 0)
        verify(top.y >= under.y && Math.abs(top.x - under.x) < 40, "under its button: " + JSON.stringify(top) + " " + JSON.stringify(under))
        popup.close()
    }
}
