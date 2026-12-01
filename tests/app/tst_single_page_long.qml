import QtQuick
import QtTest
import PeerType

// LY-15 with a long document (A4 pages, the way an article is): going into one page at a time
// far down shows that page, every page can be reached, the wheel steps one page per notch, and
// going back to continuous pages shows them.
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
}
