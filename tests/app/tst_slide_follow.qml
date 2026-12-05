import QtQuick
import QtTest
import Typstuff

// One page at a time on a deck, as a presenter works: the pages follow the cursor to the slide
// an edit of slides put it in (outline, Insert, dock; a slide of a picture alone too), Ctrl+PgDown and Ctrl+PgUp from the source,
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
    // An outline row of a slide that shows only a picture: its page, not the next slide's (the
    // first text after its call), and the cursor at its call.
    function test_the_outline_goes_to_a_slide_of_a_picture_alone() {
        setText(doc.replace("#slide(title: [Three])", "#slide[\n#rect(width: 3cm, height: 2cm)\n]\n\n#slide(title: [Three])"), 0)
        tryVerify(() => preview.pageList.count === 6, 5000, "pages: " + preview.pageList.count)
        let pictured
        tryVerify(() => (pictured = Workspace.outline.find(e => e.slide && e.text.startsWith("Untitled"))) !== undefined,
                  3000, JSON.stringify(Workspace.outline))
        toPage()
        win.openFile(pictured.path, pictured.position, false, true) // as the outline's row does
        tryCompare(preview, "shownPage", 4, 3000)
        cursorIs(pictured.position, "at the slide's call")
        compare(caretOf(pictured.position).page, 4, "its caret by the picture")
    }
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
    // One page at a time, the source active: the page follows the cursor into another slide (a
    // click, Ctrl+G), and leaves alone a page looked at while the cursor stays in its slide.
    function test_the_page_follows_the_source_cursor_to_another_slide() {
        place(at("First point"))
        tryCompare(preview, "shownPage", 0, 3000)
        place(at("Closing words"))
        tryCompare(preview, "shownPage", 4, 3000, "a click on another slide in the source")
        tryCompare(findChild(win, "pageCounter"), "text", "Slide 3 of 3", 2000)
        win.menuAction("go-to")
        const box = findChild(win, "goToLine")
        tryVerify(() => box.opened, 2000)
        box.field.text = String(text().slice(0, at("Third point")).split("\n").length)
        keyClick(Qt.Key_Return)
        tryCompare(preview, "shownPage", 1, 3000, "Ctrl+G to a line of Two")
        preview.showPage(3) // looked at by the thumbnails
        place(at("Third point", 3))
        typeRaw("x")
        settle()
        compare(preview.shownPage, 3, "typing in the same slide leaves the page looked at")
        place(at("First point"))
        tryCompare(preview, "shownPage", 0, 3000)
    }
    // Typing on the blank line before a slide, another page looked at: until the next compile
    // the slides' places are those of the text before the typing, and the cursor one character
    // on was taken for "in" the next slide, the page looked at going to it (tst_switching: a slide
    // typed after another while looking at a later one).
    function test_typing_before_a_slide_leaves_the_page_looked_at() {
        place(at("\n#slide(title: [Three]"))
        preview.showPage(0) // looked at by the thumbnails
        settle()
        typeRaw("x")
        settle()
        verify(text().indexOf("]\nx\n#slide(title: [Three]") >= 0, "typed on the blank line: " + JSON.stringify(text()))
        compare(preview.shownPage, 0, "the page looked at stays")
        place(at("Closing words"))
        tryCompare(preview, "shownPage", 4, 3000, "a move into Three still takes the page there")
    }
    // Duplicated from the outline then undone: the counter is the cursor's slide's, not the last
    // one's (round 25: "Slide 7 of 7" with the cursor in slide 6).
    function test_undo_of_a_duplicate_shows_the_cursors_slide() {
        place(at("Third point"))
        win.showPanel("outline")
        tryVerify(() => entry("Two") !== undefined, 5000)
        win.sidePanelItem.outlinePanel.slideMenu.runOn(entry("Two"), "slide-duplicate")
        tryCompare(preview.pageList, "count", 8, 5000)
        tryCompare(findChild(win, "pageCounter"), "text", "Slide 3 of 4 · step 1 of 3", 3000)
        preview.showPage(7)
        editor.undo()
        tryCompare(preview.pageList, "count", 5, 5000)
        verify(cursor() > at("#slide(title: [Two]") && cursor() < at("#slide(title: [Three]"), "the cursor in Two: " + cursor())
        tryVerify(() => counter().startsWith("Slide 2 of 3"), 3000, counter())
    }
    // The counter keeps one width (as wide as it can read), so the arrows beside it stay put.
    function test_the_arrows_stay_put_as_the_counter_changes() {
        place(at("First point"))
        const box = findChild(win, "pageCounter").parent
        tryCompare(preview, "shownPage", 0, 3000)
        const width = box.width, x = box.x
        preview.showPage(2)
        tryCompare(findChild(win, "pageCounter"), "text", "Slide 2 of 3 · step 2 of 3", 2000)
        compare(box.width, width, "the same width with a step to say")
        compare(box.x, x)
        verify(findChild(win, "pageCounter").implicitWidth <= box.width, "the longest fits")
    }
    // Continuous pages, the cursor on them: Ctrl+PgDown takes it to the next slide's first text,
    // the page shown with the gap above it (round 25: only scrolled, the page flush at the top).
    function test_next_slide_on_continuous_pages_moves_the_caret() {
        Workspace.settings.singlePage = false
        settle()
        toPage()
        place(at("First point", 2))
        preview.pageList.positionViewAtIndex(0, ListView.Beginning)
        const page = () => preview.pageList.indexAt(preview.pageList.width / 2, preview.pageList.contentY + preview.pageList.height / 2)
        keyClick(Qt.Key_PageDown, Qt.ControlModifier)
        tryVerify(() => cursor() > at("#slide(title: [Two]") && cursor() < at("#slide(title: [Three]"), 3000,
                  "on Two: " + cursor() + " of " + at("#slide(title: [Two]") + " page in view " + page() + " side " + win.cursorSide)
        keyClick(Qt.Key_PageDown, Qt.ControlModifier)
        tryVerify(() => cursor() > at("#slide(title: [Three]"), 3000, "on Three, past Two's steps: " + cursor())
        const list = preview.pageList
        const item = list.itemAtIndex(4)
        tryVerify(() => item !== null && item.y - list.contentY >= 8, 2000, "a gap above the page: " + (item ? item.y - list.contentY : "none"))
        compare(win.cursorSide, "page")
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
        // The mark is a button: to the note's line in the source (round 25: it did nothing).
        place(at("First point", 2))
        const mark = findChild(preview.pageCards.cardItem, "slideNotesMark")
        tryVerify(() => mark.visible, 3000)
        mouseClick(mark)
        tryCompare(win, "cursorSide", "source", 2000)
        compare(text().slice(cursor() - 9, cursor() + 2), "// NOTE: \n]", "the cursor on the note")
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
        tryVerify(() => menu.count > 5 && menu.itemAt(0).text === "New slide", 3000, "the deck's order")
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
