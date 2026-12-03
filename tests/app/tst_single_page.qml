import QtQuick
import QtTest
import Typstuff

// LY-15, LY-16: View → Single page: the pages one at a time (slides), each fitted to the view; PgDn and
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
    // LY-16: a page that fits is centred in the visible area, above the dock's bar (a tool, when
    // one opens, goes over its foot), not in the room left for the tools.
    function test_a_page_sits_in_the_middle() {
        const list = preview.pageList
        const dock = preview.pageDock
        const item = shownItem()
        const top = item.y - list.contentY
        const below = list.height + dock.height - dock.barHeight - top - item.height
        fuzzyCompare(top, below, 1.5, "as much room above as below: " + top + ", " + below)
        verify(preview.singleView.height >= list.height, "not less than the list's view")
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
    // A click on the page counter makes it a field: the number typed and Enter go to that page,
    // the text untouched; Esc leaves the page as it is.
    function test_typing_a_page_number() {
        const before = text()
        const counter = findChild(win, "pageCounter")
        mouseClick(counter.parent)
        const field = findChild(win, "pageField")
        tryVerify(() => field.visible && field.activeFocus, 2000, "a field to type in")
        keyClick(Qt.Key_3)
        keyClick(Qt.Key_Return)
        tryCompare(preview, "shownPage", 2, 2000)
        verify(!field.visible)
        compare(text(), before, "the digit went to the field, not the text")
        mouseClick(counter.parent)
        tryVerify(() => field.activeFocus, 2000)
        keyClick(Qt.Key_1)
        keyClick(Qt.Key_Escape)
        settle(200)
        compare(preview.shownPage, 2, "Esc: the page stays")
        verify(!field.visible)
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
    // Looking at another page (the arrows, the wheel) stays there when the carets are placed
    // again (an edit elsewhere): the pages follow the cursor only when it moves.
    // A page step puts the next page in its place at once, before anything is drawn: not
    // centred in the whole list first and moved later (the view shook on PgDn and the wheel).
    function test_a_step_places_the_page_at_once() {
        const list = preview.pageList
        for (const step of [() => keyClick(Qt.Key_PageDown), () => mouseWheel(list, list.width / 2, list.height / 2, 0, 120)]) {
            const before = list.contentY
            step() // the event handled, nothing drawn yet
            const atOnce = list.contentY
            settle(400)
            verify(list.contentY !== before, "the view moved")
            verify(Math.abs(atOnce - list.contentY) <= 1, "placed at once: " + atOnce + ", then " + list.contentY)
        }
    }
    function test_looking_elsewhere_stays() {
        preview.showPage(2)
        tryCompare(preview, "shownPage", 2, 2000)
        editor.replaceRange(at("Second slide"), at("Second slide"), "Edited ")
        settle(500)
        compare(preview.shownPage, 2, "still the page looked at")
        editor.replaceRange(at("Edited "), after("Edited "), "")
        press(Qt.Key_Right)
        tryCompare(preview, "shownPage", 0, 2000, "the cursor moving brings its page back")
    }
    // The pane wider (another layout, a moved divider): the page fitted and placed again.
    function test_a_wider_pane_places_the_page_again() {
        const where = () => shownItem().y - preview.pageList.contentY
        const first = where()
        win.menuAction("layout-one")
        try {
            tryVerify(() => Math.abs(where() - first) > 1 || shownItem().height > preview.pageList.height, 3000)
            tryVerify(() => {
                const top = where()
                return top >= 0 && top + shownItem().height <= preview.pageList.height + 1
            }, 3000, "in view: " + where() + " + " + shownItem().height + " in " + preview.pageList.height)
        } finally {
            win.menuAction("layout-split")
        }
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
    // Zoomed in past the view: a page shows from its top, the wheel scrolls through it and only
    // then turns it; back a page, its end shows.
    function test_a_page_taller_than_the_view_scrolls() {
        const list = preview.pageList
        const view = preview.singleView
        const wheel = dy => { mouseWheel(list, list.width / 2, list.height / 2, 0, dy); settle(50) }
        preview.zoom = 4
        try {
            tryVerify(() => shownItem() && shownItem().height > list.height + 200, 3000, "taller than the view")
            settle(300)
            fuzzyCompare(shownItem().y - list.contentY, view.margin, 1.5, "its top shows")
            const top = list.contentY
            wheel(-120)
            compare(preview.shownPage, 0, "the wheel scrolls within the page")
            fuzzyCompare(list.contentY, top + 120, 1.5)
            for (let i = 0; i < 30 && preview.shownPage === 0; ++i)
                wheel(-120)
            compare(preview.shownPage, 1, "at its end, the next page")
            tryVerify(() => Math.abs(shownItem().y - list.contentY - view.margin) < 1.5, 2000, "from its top")
            wheel(120)
            compare(preview.shownPage, 0, "back at the top: the page before")
            tryVerify(() => Math.abs(shownItem().y + shownItem().height + view.margin - list.contentY - list.height) < 1.5,
                      2000, "its end shows")
        } finally {
            preview.zoom = 1
        }
        tryVerify(() => shownItem().height <= view.height, 3000)
        wheel(-120)
        tryCompare(preview, "shownPage", 1, 2000, "fitting the view again, a notch is a page")
        preview.showPage(0)
    }
    // The cursor going down a tall page keeps in view; on a page that fits, nothing moves.
    function test_the_cursor_on_a_tall_page_stays_in_view() {
        const list = preview.pageList
        const low = { page: 0, x: 10, top: shownItem().heightPt - 30, height: 12 } // qmllint disable missing-property
        const y = list.contentY
        preview.scrollTo(low, "edge")
        compare(list.contentY, y, "it fits: the page stays")
        preview.zoom = 4
        try {
            tryVerify(() => shownItem() && shownItem().height > list.height + 150, 3000, "taller than the view")
            settle(300)
            verify(!preview.inView(low, 8), "near the bottom: out of view")
            preview.scrollTo(low, "edge")
            verify(preview.inView(low, 8), "brought into view")
            const high = { page: 0, x: 10, top: 5, height: 12 }
            preview.scrollTo(high, "edge")
            verify(preview.inView(high, 8), "back up: in view")
            verify(!preview.inView(low, 8), "the low place out of view again")
        } finally {
            preview.zoom = 1
        }
    }
}
