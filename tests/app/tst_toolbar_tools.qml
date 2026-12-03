import QtQuick
import QtTest
import PeerType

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
        compare(findChild(grid.contentItem, "tableSize").text, "2 × 2 table")
        keyClick(Qt.Key_Right)
        keyClick(Qt.Key_Down)
        compare(grid.rows, 3)
        compare(grid.columns, 3)
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("#table(\n  columns: 3,\n  [], [], [],\n  [], [], [],\n  [], [], [],\n)") >= 0, JSON.stringify(text()))
        compare(text().slice(cursor() - 1, cursor() + 1), "[]", "the cursor in the first cell")
    }
    function test_table_grid_stays_in_bounds() {
        click("tableButton")
        const grid = findChild(bar, "tableGrid")
        tryVerify(() => grid.opened, 2000)
        grid.choose(0, 40)
        compare(grid.rows, 1)
        compare(grid.columns, grid.maxColumns)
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
