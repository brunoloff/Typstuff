import QtQuick
import QtTest
import Typstuff

// PG-10, PG-17…PG-19: the right button's menu on the pages (Show in source, Move item up or
// down, a slide's Duplicate and Delete), Alt+click selecting a sentence, and the paragraph's
// drag handle in the margin.
AppCase {
    name: "PageMenu"

    readonly property string mainText: "= Menu\n\nFirst paragraph. It has two sentences.\n\n"
        + "Second paragraph here.\n\n- Item one\n- Item two\n\nLast paragraph.\n"
    readonly property string deck: "#set page(width: 16cm, height: 9cm)\n"
        + "#let slide(title: none, body) = [#pagebreak(weak: true)\n== #title\n\n#body]\n\n"
        + "#slide(title: [One])[\nWords of one.\n]\n\n#slide(title: [Two])[\nWords of two.\n]\n"

    function initTestCase() { openProject({ "main.typ": mainText }) }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        setText(mainText, mainText.indexOf("Second"))
        toPage()
    }
    function cleanup() {
        if (preview.pageMenu.visible)
            preview.pageMenu.close()
    }
    function pointOf(position) {
        const c = caretOf(position)
        return pagePoint(c.page, c.x + 0.3, c.top + c.height / 2)
    }
    // The page menu opened by a right click at a source position, and one of its rows.
    function menuAt(position) {
        const p = pointOf(position)
        mouseClick(preview.pageMouseArea, p.x, p.y, Qt.RightButton)
        settle(100)
        tryVerify(() => preview.pageMenu.visible, 2000, "the menu shows")
        return preview.pageMenu
    }
    function row(menu, name) {
        for (let i = 0; i < menu.count; ++i)
            if (menu.itemAt(i).objectName === name)
                return menu.itemAt(i)
        fail("no row " + name)
    }

    function test_show_in_source() {
        const menu = menuAt(at("paragraph here", 3))
        row(menu, "pageShowInSource").triggered()
        settle(100)
        compare(win.cursorSide, "source")
        cursorIs(at("paragraph here", 3), "the cursor at the place clicked")
    }
    function test_move_item_down_and_up() {
        let menu = menuAt(at("Second", 2))
        verify(row(menu, "pageMoveUp").enabled && row(menu, "pageMoveDown").enabled)
        row(menu, "pageMoveDown").triggered()
        settle()
        verify(text().indexOf("- Item two\n\nSecond paragraph here.\n\nLast") >= 0, JSON.stringify(text()))
        editor.undo()
        compare(text(), mainText, "one step to undo")
        settle() // the undone lines selected again
        menu = menuAt(at("Item two", 2))
        row(menu, "pageMoveUp").triggered()
        settle()
        verify(text().indexOf("- Item two\n- Item one") >= 0, "a list item moves alone: " + JSON.stringify(text()))
    }
    // The heading moves its whole section (ED-31): the only one has no sibling to pass either way
    // (its line alone moved down into its own text before).
    function test_nothing_to_move_at_the_start() {
        const menu = menuAt(at("Menu", 2))
        verify(!row(menu, "pageMoveUp").enabled, "the first line cannot go up")
        verify(!row(menu, "pageMoveDown").enabled, "the only section has no sibling below")
        verify(!row(menu, "pageDuplicateSlide").visible, "no slide commands outside a slide")
    }
    function test_slide_commands_in_a_slide() {
        setText(deck, deck.indexOf("Words of two"))
        tryVerify(() => preview.pageList.count === 2, 5000, "two slides")
        const menu = menuAt(at("Words of two", 2))
        verify(row(menu, "pageDuplicateSlide").visible && row(menu, "pageDeleteSlide").visible)
        row(menu, "pageDuplicateSlide").triggered()
        settle()
        compare(text().split("#slide(title: [Two])").length - 1, 2, "the slide duplicated")
        editor.undo()
        settle()
        const again = menuAt(at("Words of one", 2))
        row(again, "pageDeleteSlide").triggered()
        settle()
        verify(text().indexOf("Words of one") < 0 && text().indexOf("Words of two") >= 0, JSON.stringify(text()))
    }

    // PG-17: Alt+click selects the sentence (Ctrl+click goes to the source).
    function test_alt_click_selects_a_sentence() {
        const p = pointOf(at("two sentences", 2))
        mouseClick(preview.pageMouseArea, p.x, p.y, Qt.LeftButton, Qt.AltModifier)
        settle(100)
        compare(editor.selectedText, "It has two sentences.")
        compare(win.cursorSide, "page")
        const q = pointOf(at("First", 2))
        mouseClick(preview.pageMouseArea, q.x, q.y, Qt.LeftButton, Qt.AltModifier)
        settle(100)
        compare(editor.selectedText, "First paragraph.")
    }
    function test_help_says_what_the_mouse_does() {
        const menu = Qt.createComponent("Typstuff", "HelpMenu").createObject(win.contentItem)
        let help = null
        for (let i = 0; i < menu.count; ++i)
            if (menu.itemAt(i).subMenu && menu.itemAt(i).subMenu.objectName === "mouseHelp")
                help = menu.itemAt(i).subMenu
        verify(help !== null, "Help has the mouse's list")
        const rows = []
        for (let i = 0; i < help.count; ++i)
            rows.push(help.itemAt(i).shortcutText)
        verify(rows.includes("Triple-click") && rows.includes("Alt+click"), JSON.stringify(rows))
        menu.destroy()
    }

    // PG-18: the handle beside the paragraph under the mouse; dropped on another, it moves there.
    function hoverAt(position) {
        const p = pointOf(position)
        mouseMove(preview.pageMouseArea, p.x, p.y)
        const handle = preview.pageHover.handle
        tryVerify(() => handle.block !== null && handle.block.from <= position && position <= handle.block.to
                  && findChild(handle, "blockHandle").visible, 2000, "the handle shows beside the block")
        return handle
    }
    function dragHandle(handle, to) {
        const grip = findChild(handle, "blockHandle")
        const target = pointOf(to)
        const start = grip.mapToItem(preview.pageMouseArea, grip.width / 2, grip.height / 2)
        mousePress(grip, grip.width / 2, grip.height / 2)
        mouseMove(grip, grip.width / 2, grip.height / 2 + 5)
        const end = preview.pageMouseArea.mapToItem(grip, start.x, target.y)
        mouseMove(grip, end.x, end.y)
        verify(handle.target !== null, "a block to go to")
        mouseRelease(grip, end.x, end.y)
        settle()
    }
    function test_drag_a_paragraph_down() {
        const handle = hoverAt(at("First", 3))
        compare(text().slice(handle.block.from, handle.block.to), "First paragraph. It has two sentences.")
        dragHandle(handle, at("Second", 3))
        verify(text().indexOf("Second paragraph here.\n\nFirst paragraph.") >= 0, JSON.stringify(text()))
        compare(win.cursorSide, "page")
        editor.undo()
        compare(text(), mainText, "one step to undo")
    }
    function test_drag_an_item_up_and_a_paragraph_to_the_end() {
        dragHandle(hoverAt(at("Item two", 3)), at("Item one", 3))
        verify(text().indexOf("- Item two\n- Item one\n") >= 0, "the item before the one above: " + JSON.stringify(text()))
        dragHandle(hoverAt(at("First", 3)), at("Last", 3))
        verify(text().endsWith("Last paragraph.\n\nFirst paragraph. It has two sentences.\n"), JSON.stringify(text()))
    }
    function test_dropped_on_itself_nothing_moves() {
        const handle = hoverAt(at("Second", 3))
        const grip = findChild(handle, "blockHandle")
        mousePress(grip, grip.width / 2, grip.height / 2)
        mouseMove(grip, grip.width / 2, grip.height / 2 + 3)
        mouseRelease(grip, grip.width / 2, grip.height / 2 + 3)
        settle()
        compare(text(), mainText)
    }
    // ED-29, PG-10: a right click on a misspelt word on the pages offers its corrections and
    // "Add to the dictionary" first, as in the source; elsewhere none.
    function test_corrections_on_the_pages() {
        if (!Workspace.spelling.available)
            skip("no Hunspell or no en_US dictionary")
        Workspace.settings.spellCheck = true
        setText(mainText.replace("Second paragraph", "Second paragrapf"), 0)
        toPage()
        tryVerify(() => editor.spelling.words.length === 1, 5000, "the word checked")
        let menu = menuAt(at("paragrapf", 3))
        compare(menu.itemAt(0).objectName, "suggestion")
        let fix = null
        for (let i = 0; i < menu.count; ++i)
            if (menu.itemAt(i).text === "paragraph")
                fix = menu.itemAt(i)
        verify(fix !== null, "suggested")
        verify(row(menu, "addToDictionary") !== undefined)
        fix.triggered()
        menu.close()
        verify(text().indexOf("Second paragraph here") >= 0, text())
        menu = menuAt(at("Last", 1))
        compare(menu.itemAt(0).text, "Cut", "no corrections off a misspelt word")
    }
    // A right click on text an animated slide shows on several pages, the cursor on another of
    // its copies and the keyboard in the dock's field: the cursor goes to the copy clicked and the
    // pages stay where they are (round 25: they scrolled to the copy the cursor had been on).
    function test_right_click_on_another_copy_keeps_the_view() {
        const steps = "#set page(width: 16cm, height: 9cm)\n"
            + "#let slide(title: none, steps: 1, body) = for k in range(1, steps + 1) [#pagebreak(weak: true)\n== #title\n\n#body]\n\n"
            + "#slide(title: [One])[\nWords of one.\n]\n\n#slide(title: [Two], steps: 3)[\nThe algorithm Designer.\n]\n"
        setText(steps, steps.indexOf("algorithm") + 2)
        toPage()
        tryVerify(() => preview.pageList.count === 4, 5000)
        const list = preview.pageList
        list.contentY = list.itemAtIndex(1).y
        settle()
        place(at("algorithm", 2))
        tryVerify(() => myCaret() !== null && myCaret().page !== 3, 2000, "the cursor on an earlier copy")
        tryVerify(() => preview.pageCards.isOpen && findChild(preview.pageCards.cardItem, "revealField") !== null, 3000)
        mouseClick(findChild(preview.pageCards.cardItem, "revealField"))
        const c = Workspace.carets.caretNear(editor.path, at("algorithm", 4), 3)
        compare(c.page, 3, "the last step's copy")
        const p = pagePoint(3, c.x + 0.3, c.top + c.height / 2)
        const y = list.contentY
        mouseClick(preview.pageMouseArea, p.x, p.y, Qt.RightButton)
        settle()
        tryVerify(() => preview.pageMenu.visible, 2000)
        compare(cursor(), at("algorithm", 4))
        compare(myCaret().page, 3, "on the copy clicked")
        compare(list.contentY, y, "the pages did not move")
    }
}
