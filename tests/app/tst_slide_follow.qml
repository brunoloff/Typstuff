import QtQuick
import QtTest
import PeerType

// One page at a time on a deck, as a presenter works: the pages follow the cursor to the slide
// an edit of slides put it in (outline, Insert, dock), Ctrl+PgDown and Ctrl+PgUp from the source,
// the arrows under the pages keeping the cursor in the slide shown, a speaker note at the end of
// the slide (marked in the dock), the outline's menu marking its row and offering Undo, the Insert
// menu that always acts, and the counter of a past version's pages.
AppCase {
    name: "SlideFollow"

    readonly property string doc: "#set page(width: 16cm, height: 9cm)\n"
        + "#let slide(title: none, steps: 1, body) = for k in range(1, steps + 1) [#pagebreak(weak: true)\n== #title\n\n#body]\n"
        + "#let pause = []\n\n"
        + "#slide(title: [One])[\n- First point here.\n- Second point.\n]\n\n"
        + "#slide(title: [Two], steps: 3)[\n- Third point.\n#pause\n- Fourth point.\n]\n\n"
        + "#slide(title: [Three])[\nClosing words.\n]\n"

    function initTestCase() {
        openProject({ "main.typ": doc }, "main.typ", true)
        tryVerify(() => preview.pageList.count === 5, 10000, "a page for each step: " + preview.pageList.count)
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        Workspace.settings.singlePage = true
        setText(doc, 0)
        toSource()
        tryVerify(() => slideMap().slides.length === 3, 3000, "the slides found on the pages")
    }
    function cleanup() {
        Workspace.settings.singlePage = false
        if (Workspace.previewing !== "")
            Workspace.exitPreview()
    }
    function cleanupTestCase() { Workspace.settings.singlePage = false }
    function slideMap() { return preview.pageDock.slideMap }
    function counter() { return findChild(win, "pageCounter").text }
    function entry(title) { return Workspace.outline.find(e => e.text === title && e.slide) }

    // After an edit of slides the pages show the slide the cursor went to, not the one in view.
    function test_pages_follow_a_slide_duplicated_from_the_outline() {
        win.showPanel("outline")
        tryVerify(() => entry("Three") !== undefined && entry("Three").position === at("#slide(title: [Three]"), 5000,
                  "the outline of this text: " + JSON.stringify(Workspace.outline))
        preview.showPage(0)
        win.sidePanelItem.outlinePanel.slideMenu.runOn(entry("Three"), "slide-duplicate")
        tryCompare(preview.pageList, "count", 6, 5000)
        tryCompare(preview, "shownPage", 5, 3000, "the copy, where the cursor is")
        tryCompare(findChild(win, "pageCounter"), "text", "Slide 4 of 4", 3000)
    }
    function test_pages_follow_a_new_slide_and_a_move() {
        preview.showPage(4)
        place(at("First point"))
        win.menuAction("slide-new")
        tryCompare(preview.pageList, "count", 6, 5000)
        tryCompare(preview, "shownPage", 1, 3000, "the new slide after One")
        place(at("Closing words"))
        preview.showPage(0)
        win.menuAction("slide-up")
        settle()
        verify(at("#slide(title: [Three]") < at("#slide(title: [Two]"), "Three moved before Two")
        tryVerify(() => myCaret() !== null && myCaret().page === preview.shownPage, 3000, "the pages on Three")
        compare(counter(), "Slide 2 of 3", "the new slide, empty, shows no text to count")
    }
    // Ctrl+PgDown and Ctrl+PgUp in the source: the next slide past its steps, the cursor on its
    // first text; past the last nothing moves.
    function test_next_slide_from_the_source() {
        place(at("First point"))
        verify(editor.editorFocused)
        keyClick(Qt.Key_PageDown, Qt.ControlModifier)
        tryCompare(preview, "shownPage", 1, 3000)
        tryVerify(() => cursor() > at("#slide(title: [Two]") && cursor() < at("#slide(title: [Three]"), 3000, "on Two: " + cursor())
        compare(win.cursorSide, "source", "the source keeps the keys")
        keyClick(Qt.Key_PageDown, Qt.ControlModifier)
        tryCompare(preview, "shownPage", 4, 3000, "past Two's steps")
        const last = cursor()
        keyClick(Qt.Key_PageDown, Qt.ControlModifier)
        settle()
        compare(cursor(), last, "no slide after the last")
        keyClick(Qt.Key_PageUp, Qt.ControlModifier)
        tryCompare(preview, "shownPage", 1, 3000)
    }
    function test_next_slide_from_the_outline_with_continuous_pages() {
        Workspace.settings.singlePage = false
        place(at("Closing words"))
        win.showPanel("outline")
        findChild(win.sidePanelItem.outlinePanel, "outlineRows").forceActiveFocus()
        keyClick(Qt.Key_PageUp, Qt.ControlModifier)
        tryVerify(() => cursor() > at("#slide(title: [Two]") && cursor() < at("#slide(title: [Three]"), 3000, "on Two: " + cursor())
    }
    // The arrows under the pages: through a slide's steps the cursor stays; on to another
    // slide it goes there, so the counter and the cursor agree.
    function test_the_arrows_keep_the_cursor_in_the_slide_shown() {
        place(at("First point"))
        preview.showPage(0)
        slideMap().look(1)
        compare(preview.shownPage, 1)
        tryVerify(() => cursor() > at("#slide(title: [Two]"), 3000, "the cursor to Two: " + cursor())
        place(at("Fourth point", 2))
        const kept = cursor()
        slideMap().look(1)
        compare(preview.shownPage, 2)
        settle()
        compare(cursor(), kept, "a step of the same slide: the cursor stays")
    }
    // Insert → Speaker note in the middle of a list: at the end of the slide, before its "]".
    function test_speaker_note_at_the_end_of_the_slide() {
        place(at("First point"))
        win.menuAction("insert-note")
        verify(text().indexOf("- Second point.\n// NOTE: \n]") >= 0, JSON.stringify(text()))
        compare(text().slice(cursor() - 9, cursor()), "// NOTE: ", "the cursor after it")
        toPage()
        tryVerify(() => preview.pageCards.isOpen && findChild(preview.pageCards.cardItem, "slideNotesMark") !== null, 3000)
        tryVerify(() => findChild(preview.pageCards.cardItem, "slideNotesMark").visible, 3000, "the slide has notes")
        place(at("Closing words"))
        tryVerify(() => !findChild(preview.pageCards.cardItem, "slideNotesMark").visible, 3000, "this one has none")
    }
    function test_speaker_note_outside_a_slide() {
        place(at("#let pause"))
        win.menuAction("insert-note")
        verify(text().indexOf("#let pause = []\n// NOTE: \n") >= 0, "after the line, as before: " + JSON.stringify(text()))
    }
    // The outline's menu marks the row it acts on; what it did is said, with Undo.
    function test_outline_menu_marks_its_row_and_offers_undo() {
        win.showPanel("outline")
        const rows = findChild(win.sidePanelItem.outlinePanel, "outlineRows")
        tryVerify(() => rows.model.some(e => e.text === "Three"), 5000)
        place(at("First point"))
        const i = rows.model.findIndex(e => e.text === "Three")
        tryVerify(() => rows.itemAtIndex(i) !== null, 2000)
        const row = rows.itemAtIndex(i)
        mouseClick(row, 30, 10, Qt.RightButton)
        const menu = win.sidePanelItem.outlinePanel.slideMenu
        tryVerify(() => menu.opened, 2000)
        verify(row.marked, "the row right-clicked")
        verify(!rows.itemAtIndex(rows.model.findIndex(e => e.text === "One")).marked, "not the cursor's")
        findChild(menu, "outlineSlideDelete").triggered()
        menu.close()
        compare(text().indexOf("[Three]"), -1, "deleted")
        const toast = findChild(editor, "toastAction")
        tryVerify(() => toast !== null && toast.visible && toast.text === "Undo", 2000)
        compare(findChild(editor, "toast").text, "Deleted slide “Three”")
        mouseClick(toast)
        compare(text(), doc, "undone")
    }
    // The Insert menu's items belong to it: a garbage collection while it shows (as after a save
    // and a compile) leaves them all, and one still acts at the editor's cursor.
    function test_insert_menu_items_survive_garbage_collection() {
        const menu = findChild(win, "insertMenu")
        tryVerify(() => menu.count > 10, 3000)
        const n = menu.count
        menu.open()
        tryVerify(() => menu.opened, 2000)
        for (let k = 0; k < 5; ++k) {
            gc()
            wait(20)
        }
        compare(menu.count, n)
        const note = [...Array(n).keys()].map(k => menu.itemAt(k)).find(it => it && it.text === "Speaker note")
        verify(note !== undefined, "the speaker note is there")
        place(at("Closing words"))
        note.triggered()
        menu.close()
        verify(text().indexOf("Closing words.\n// NOTE: \n]") >= 0, JSON.stringify(text()))
    }
    // The order (a deck's or an article's) changes while the menu is shut, not under the mouse.
    function test_insert_menu_keeps_its_items_while_open() {
        const menu = findChild(win, "insertMenu")
        tryCompare(menu.itemAt(0), "text", "New slide", 3000)
        menu.open()
        setText("= An article\n\nText.\n", 0)
        tryVerify(() => !Workspace.outline.some(e => e.slide), 5000)
        compare(menu.itemAt(0).text, "New slide", "the same items while it shows")
        menu.close()
        tryCompare(menu.itemAt(0), "text", "Theorem", 2000)
    }
    // A past version's pages are counted as pages, said so: not slides of the deck as it is.
    function test_history_preview_counts_pages() {
        Workspace.history.refresh()
        tryVerify(() => Workspace.history.groups.length > 0, 5000)
        tryCompare(findChild(win, "pageCounter"), "text", "Slide 1 of 3", 3000)
        Workspace.previewCommit(Workspace.history.groups[0].commits[0].hash)
        tryVerify(() => Workspace.previewing !== "", 5000)
        tryVerify(() => /^Page \d+ of 5$/.test(counter()), 3000, counter())
        Workspace.exitPreview()
        tryCompare(findChild(win, "pageCounter"), "text", "Slide 1 of 3", 3000)
    }
}
