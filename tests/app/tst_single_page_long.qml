import QtQuick
import QtTest
import Typstuff

// LY-15 with a long document (A4 pages, the way an article is): going into one page at a time
// far down shows that page, every page can be reached, the wheel steps one page per notch, and
// going back to continuous pages shows them. LY-17 (the page strip), LY-18 (Ctrl+G), LY-19
// (Shift+wheel).
AppCase {
    name: "SinglePageLong"

    readonly property string doc: {
        let t = "= Article\n\n"
        for (let i = 1; i <= 11; ++i)
            t += "Page " + i + " words. " + "Some more words to fill a line. ".repeat(20) + "\n\n" + (i < 11 ? "#pagebreak()\n\n" : "")
        return t
    }

    function initTestCase() {
        openProject({ "main.typ": doc }, "main.typ")
        tryVerify(() => preview.pageList.count === 11, 10000)
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        Workspace.settings.singlePage = false
        settle()
    }
    function cleanupTestCase() { Workspace.settings.singlePage = false }
    // The page in the middle of the view, if one is there (not a gap between pages).
    function pageInView() {
        const list = preview.pageList
        const index = list.indexAt(list.width / 2, list.contentY + list.height / 2)
        return index
    }
    function counter() { return findChild(win, "pageCounter").text }

    function test_into_single_page_far_down_shows_the_page() {
        toPage()
        place(at("Page 10 words"))
        settle(300)
        Workspace.settings.singlePage = true
        tryCompare(preview, "shownPage", 9, 3000)
        tryCompare(this, "pageInViewNow", 9, 3000)
        compare(counter(), "10 / 11")
    }
    property int pageInViewNow: preview ? pageInView() : -1
    function test_every_page_can_be_reached() {
        Workspace.settings.singlePage = true
        toPage()
        place(at("Page 1 words"))
        tryCompare(preview, "shownPage", 0, 3000)
        for (let i = 1; i < 11; ++i) {
            press(Qt.Key_PageDown)
            tryCompare(preview, "shownPage", i, 2000)
            tryVerify(() => pageInView() === i, 2000, "page " + (i + 1) + " shows: " + pageInView())
        }
        compare(counter(), "11 / 11")
    }
    function test_the_wheel_steps_one_page_a_notch() {
        Workspace.settings.singlePage = true
        toPage()
        place(at("Page 5 words"))
        tryCompare(preview, "shownPage", 4, 3000)
        const where = cursor()
        const list = preview.pageList
        for (let i = 0; i < 3; ++i) {
            mouseWheel(list, list.width / 2, list.height / 2, 0, 120)
            tryCompare(preview, "shownPage", 3 - i, 2000)
        }
        // Two notches that come as one event are two pages.
        mouseWheel(list, list.width / 2, list.height / 2, 0, -240)
        tryCompare(preview, "shownPage", 3, 2000)
        compare(cursor(), where, "looking at other pages leaves the cursor where it was")
        typeRaw("Q")
        tryCompare(preview, "shownPage", 4, 3000) // typing shows the cursor's page again
    }
    function test_back_to_continuous_shows_the_pages() {
        Workspace.settings.singlePage = true
        toPage()
        place(at("Page 10 words"))
        tryCompare(preview, "shownPage", 9, 3000)
        Workspace.settings.singlePage = false
        settle(300)
        tryVerify(() => pageInView() >= 8 && pageInView() <= 10, 3000, "a page in view, near the cursor's: " + pageInView())
    }
    // Shift+wheel turns five pages a notch, and stops at the last.
    function test_shift_wheel_turns_five_pages() {
        Workspace.settings.singlePage = true
        toPage()
        place(at("Page 1 words"))
        tryCompare(preview, "shownPage", 0, 3000)
        const list = preview.pageList
        const shiftWheel = dy => mouseWheel(list, list.width / 2, list.height / 2, 0, dy, Qt.NoButton, Qt.ShiftModifier)
        shiftWheel(-120)
        tryCompare(preview, "shownPage", 5, 2000)
        shiftWheel(-120)
        tryCompare(preview, "shownPage", 10, 2000)
        shiftWheel(-120)
        settle(200)
        compare(preview.shownPage, 10, "past the end: the last page stays")
        shiftWheel(120)
        tryCompare(preview, "shownPage", 5, 2000)
        // Sent sideways (as some systems turn Shift+wheel), it turns pages all the same.
        mouseWheel(list, list.width / 2, list.height / 2, 120, 0, Qt.NoButton, Qt.ShiftModifier)
        tryCompare(preview, "shownPage", 0, 2000)
    }
    // Ctrl+G on the pages opens the page counter's field, in continuous pages too: the page
    // typed comes to the top of the view. From the source it does nothing.
    function test_ctrl_g_goes_to_a_page() {
        toPage()
        place(at("Page 1 words"))
        const field = findChild(win, "pageField")
        keyClick(Qt.Key_G, Qt.ControlModifier)
        tryVerify(() => field.visible && field.activeFocus, 2000, "the field to type in")
        keyClick(Qt.Key_9)
        keyClick(Qt.Key_Return)
        tryVerify(() => pageInView() === 8, 3000, "page 9 shows: " + pageInView())
        verify(!field.visible)
        toSource()
        keyClick(Qt.Key_G, Qt.ControlModifier)
        settle(100)
        verify(!field.visible, "not from the source")
    }
    // One page at a time, a strip of thumbnails above the page: the page shown outlined, a
    // click shows another; View hides it (and continuous pages have none).
    function test_the_page_strip() {
        Workspace.settings.singlePage = true
        Workspace.settings.pageStrip = true
        toPage()
        place(at("Page 3 words"))
        tryCompare(preview, "shownPage", 2, 3000)
        const strip = preview.pageStrip
        tryVerify(() => strip.visible && strip.list.count === 11, 3000, "the strip shows the pages")
        const third = findChild(strip.list, "thumb:2")
        verify(third && third.current, "the page shown is outlined")
        const where = cursor()
        strip.list.positionViewAtIndex(7, ListView.Contain)
        const eighth = findChild(strip.list, "thumb:7")
        mouseClick(eighth)
        tryCompare(preview, "shownPage", 7, 2000)
        compare(cursor(), where, "looking: the cursor stays")
        const tall = preview.pageList.height
        Workspace.settings.pageStrip = false
        tryVerify(() => !strip.visible && preview.pageList.height > tall, 3000, "hidden, the pages have its room")
        Workspace.settings.pageStrip = true
        Workspace.settings.singlePage = false
        tryVerify(() => !strip.visible, 3000, "no strip with continuous pages")
    }
    // The wheel over the strip turns pages as over the page (Shift: five a notch); a sideways
    // swipe scrolls the strip itself.
    function test_the_wheel_over_the_strip_turns_pages() {
        Workspace.settings.singlePage = true
        Workspace.settings.pageStrip = true
        toPage()
        place(at("Page 3 words"))
        tryCompare(preview, "shownPage", 2, 3000)
        const strip = preview.pageStrip
        tryVerify(() => strip.visible && strip.list.count === 11, 3000, "the strip shows the pages")
        const where = cursor()
        mouseWheel(strip.list, 40, strip.list.height / 2, 0, -120)
        tryCompare(preview, "shownPage", 3, 2000)
        mouseWheel(strip.list, 40, strip.list.height / 2, 0, 120)
        tryCompare(preview, "shownPage", 2, 2000)
        mouseWheel(strip.list, 40, strip.list.height / 2, 0, -120, Qt.NoButton, Qt.ShiftModifier)
        tryCompare(preview, "shownPage", 7, 2000)
        compare(cursor(), where, "looking: the cursor stays")
        strip.list.positionViewAtBeginning()
        verify(strip.list.contentWidth > strip.list.width, "the strip is wider than its view: " + strip.list.contentWidth + " > " + strip.list.width)
        const x0 = strip.list.contentX
        mouseWheel(strip.list, 40, strip.list.height / 2, -120, 0)
        tryVerify(() => strip.list.contentX > x0, 2000, "sideways scrolls the strip")
        compare(preview.shownPage, 7, "and turns no page")
    }
    function shownItem() { return preview.pageList.itemAtIndex(preview.shownPage) }
}
