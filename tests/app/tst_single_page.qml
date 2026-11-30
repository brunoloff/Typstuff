import QtQuick
import QtTest
import PeerType

// LY-15: View → Single page: the pages one at a time (slides), each fitted to the view; PgDn and
// PgUp (and the wheel, and the arrows under the pages) step a page, the cursor with it; the
// cursor going to another page shows that one.
AppCase {
    name: "SinglePage"

    readonly property string doc: "#set page(width: 16cm, height: 9cm)\n= One\n\nFirst slide.\n\n#pagebreak()\n= Two\n\n"
        + "Second slide.\n\n#pagebreak()\n= Three\n\nThird slide.\n"

    function initTestCase() {
        openProject({ "main.typ": doc }, "main.typ")
        tryVerify(() => preview.pageList.count === 3, 10000)
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        Workspace.settings.singlePage = true
        settle()
        toPage()
        place(at("First slide"))
        tryCompare(preview, "shownPage", 0, 3000)
    }
    function cleanupTestCase() { Workspace.settings.singlePage = false }
    function shownItem() { return preview.pageList.itemAtIndex(preview.shownPage) }

    function test_a_page_fits_the_view() {
        const item = shownItem()
        verify(item.sheetItem.width <= preview.pageList.width && item.height <= preview.pageList.height,
               "fits: " + item.sheetItem.width + "×" + item.height + " in " + preview.pageList.width + "×" + preview.pageList.height)
        const top = item.y - preview.pageList.contentY
        verify(top >= 0 && top + item.height <= preview.pageList.height, "in view, at " + top)
        compare(findChild(win, "pageCounter").text, "1 / 3")
    }
    function test_page_down_and_up_step_a_slide_with_the_cursor() {
        press(Qt.Key_PageDown)
        tryCompare(preview, "shownPage", 1, 2000)
        verify(cursor() >= at("= Two") && cursor() <= after("Second slide."), "the cursor on slide 2: " + cursor())
        compare(findChild(win, "pageCounter").text, "2 / 3")
        press(Qt.Key_PageDown)
        tryCompare(preview, "shownPage", 2, 2000)
        press(Qt.Key_PageDown)
        compare(preview.shownPage, 2, "the last stays")
        press(Qt.Key_PageUp)
        tryCompare(preview, "shownPage", 1, 2000)
    }
    function test_the_cursor_moving_to_another_page_shows_it() {
        editor.setCursor(at("Third slide"))
        tryCompare(preview, "shownPage", 2, 3000)
        editor.setCursor(at("First slide"))
        tryCompare(preview, "shownPage", 0, 3000)
    }
    function test_the_wheel_steps_a_page() {
        const list = preview.pageList
        mouseWheel(list, list.width / 2, list.height / 2, 0, -120)
        tryCompare(preview, "shownPage", 1, 2000)
        mouseWheel(list, list.width / 2, list.height / 2, 0, 120)
        tryCompare(preview, "shownPage", 0, 2000)
    }
    function test_continuous_again() {
        Workspace.settings.singlePage = false
        settle()
        verify(preview.pageList.spacing < 50, "pages one after another again")
        verify(shownItem().sheetItem.width > preview.pageList.width - 60, "fitted to the width again")
    }
    // The page stays where it is shown: stepping, or moving the cursor in it, does not move it.
    function test_the_page_keeps_its_place() {
        const where = () => shownItem().y - preview.pageList.contentY
        const first = where()
        press(Qt.Key_PageDown)
        tryCompare(preview, "shownPage", 1, 2000)
        settle(300)
        fuzzyCompare(where(), first, 1.5, "the next page where the first was")
        press(Qt.Key_Down)
        settle(300)
        fuzzyCompare(where(), first, 1.5, "moving the cursor in it: still there")
        press(Qt.Key_PageUp)
        tryCompare(preview, "shownPage", 0, 2000)
        settle(300)
        fuzzyCompare(where(), first, 1.5)
    }
}
