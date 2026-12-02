import QtQuick
import QtTest
import PeerType

// Ctrl+Enter between the source and the pages on a slide deck: slides made by a call, blank
// lines and code between them, list items.
AppCase {
    name: "Switching"

    readonly property string doc: "#set page(width: 16cm, height: 9cm)\n"
        + "#let slide(title: none, body) = [#pagebreak(weak: true)\n== #title\n\n#body]\n\n"
        + "#slide(title: [One])[\n- First point here.\n- Second point.\n]\n\n"
        + "#slide(title: [Two])[\n- Third point.\n- Fourth point.\n]\n\n#grid(columns: 2, [Small print.], [Other.])\n"

    function initTestCase() { openProject({ "main.typ": doc, "other.typ": "Other text.\n" + slides(30) }, "main.typ") }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        Workspace.settings.closeBrackets = true // some tests type with it off
        setText(doc, 0)
        toSource()
    }

    // From code that shows nothing (a call's name, a blank line between slides), the cursor
    // goes to the text its caret stands at on the pages: typing goes where it shows.
    function test_into_the_pages_from_code_data() {
        return [
            { tag: "in a call's name", needle: "#slide(title: [Two]", offset: 3 },
            { tag: "a blank line between slides", needle: "\n\n#slide(title: [Two]", offset: 1 },
        ]
    }
    function test_into_the_pages_from_code(data) {
        place(at(data.needle, data.offset))
        settle(300)
        verify(!myCaret().exact, "nothing shows there")
        win.toggleCursorSide()
        compare(win.cursorSide, "page")
        tryVerify(() => myCaret().exact, 3000, "the cursor on text that shows")
        typeRaw("Q")
        verify(text().indexOf("#slide(title: [Two])") >= 0, "the code untouched: " + JSON.stringify(text().slice(150)))
        verify(/Q/.test(text()), "typed into text")
    }
    // From text, the cursor stays where it is.
    function test_into_the_pages_from_text() {
        place(at("Third point", 3))
        settle(300)
        win.toggleCursorSide()
        compare(cursor(), at("Third point", 3))
    }
    function shownPage() {
        const l = preview.pageList
        return l.indexAt(l.width / 2, l.contentY + l.height / 2)
    }
    function slides(n) {
        let t = ""
        for (let i = 1; i <= n; ++i)
            t += "#slide(title: [Slide " + i + "])[\n- Point " + i + ".\n]\n\n"
        return t
    }
    // Typing a new slide in the source (the rest an error until its bracket closes, the pages
    // falling back to the top meanwhile) gives the view back once it compiles again.
    function test_the_view_comes_back_after_an_error_data() {
        return [
            { tag: "typing where the pages show", typeAt: "Point 5.\n]\n", shown: 4, back: 5 },
            { tag: "typing elsewhere", typeAt: "Point 2.\n]\n", shown: 5, back: 6 },
        ]
    }
    // The slide is typed with its closers left for later (not typed for you), as an error.
    function test_the_view_comes_back_after_an_error(data) {
        const l = preview.pageList
        Workspace.settings.closeBrackets = false
        setText(doc.slice(0, doc.indexOf("#slide(")) + slides(8), 0)
        tryVerify(() => l.count === 8, 5000)
        place(after(data.typeAt))
        settle(300)
        l.positionViewAtIndex(data.shown, ListView.Center)
        settle(300)
        compare(shownPage(), data.shown)
        type("#slide(title: [New])[\n- New point")
        tryVerify(() => Workspace.errorsShownAsCode, 3000, "the rest shown as code")
        type("\n]\n")
        tryVerify(() => !Workspace.errorsShownAsCode && l.count === 9, 3000)
        tryCompare(this, "shownNow", data.back, 3000)
    }
    // In single-page view too: the page looked at (not the first) comes back after the error.
    function test_the_page_comes_back_after_an_error_in_single_page() {
        const l = preview.pageList
        setText(doc.slice(0, doc.indexOf("#slide(")) + slides(8), 0)
        tryVerify(() => l.count === 8, 5000)
        Workspace.settings.singlePage = true
        Workspace.settings.closeBrackets = false
        try {
            place(after("Point 2.\n]\n")) // the cursor on slide 2, the pages looking at slide 6
            settle(300)
            preview.showPage(5)
            settle(300)
            type("#slide(title: [New])[\n- New point")
            tryVerify(() => Workspace.errorsShownAsCode, 3000, "the rest shown as code")
            settle(300)
            const item = l.itemAtIndex(preview.shownPage)
            verify(item !== null && item.y + item.height > l.contentY && item.y < l.contentY + l.height,
                   "meanwhile the page counted is the one in view: page " + preview.shownPage + " of " + l.count
                   + (item ? " at " + item.y + ", the view at " + l.contentY : ""))
            type("\n]\n")
            tryVerify(() => !Workspace.errorsShownAsCode && l.count === 9, 3000)
            tryCompare(preview, "shownPage", 6, 3000) // the same slide, one added before it
        } finally {
            Workspace.settings.singlePage = false
        }
    }
    // The cursor's line, in lines from the top and the bottom of the source view.
    function linesFromEdges() {
        const r = area.positionToRectangle(cursor())
        const f = editor.flick
        return { top: (r.y - f.contentY) / r.height, bottom: (f.contentY + f.height - r.y - r.height) / r.height }
    }
    // From the pages to the source: the cursor's line with lines around it, not at an edge.
    function test_into_the_source_the_line_has_context() {
        setText(doc.slice(0, doc.indexOf("#slide(")) + slides(30), 0)
        place(at("Point 20."))
        editor.flick.contentY = area.positionToRectangle(cursor()).y - editor.flick.height + 20 // at the bottom edge
        verify(linesFromEdges().bottom < 1, JSON.stringify(linesFromEdges()))
        toPage()
        win.toggleCursorSide()
        compare(win.cursorSide, "source")
        const e = linesFromEdges()
        verify(e.top >= 3 && e.bottom >= 3, "lines around it: " + JSON.stringify(e))
        // Already well in view: the source keeps still.
        const y = editor.flick.contentY
        toPage()
        win.toggleCursorSide()
        compare(editor.flick.contentY, y)
    }
    // Another file opened for the first time, and again later: its cursor in view.
    function test_another_file_shows_its_cursor() {
        setText(doc.slice(0, doc.indexOf("#slide(")) + slides(30), 0)
        place(at("Point 29."))
        editor.showPosition(cursor())
        settle(100)
        verify(editor.flick.contentY > 200, "main scrolled down")
        openFile("other.typ")
        tryVerify(() => linesFromEdges().top >= 0 && linesFromEdges().bottom >= 0, 2000, "first time: " + JSON.stringify(linesFromEdges()))
        place(at("Point 25."))
        editor.flick.contentY = 0 // looking elsewhere, the cursor off screen
        openFile("main.typ")
        openFile("other.typ")
        tryVerify(() => linesFromEdges().top >= 3 && linesFromEdges().bottom >= 3, 2000, "again, with lines around: " + JSON.stringify(linesFromEdges()))
        place(at("Point 20."))
        editor.flick.contentY = area.positionToRectangle(cursor()).y - 2 // its line flush with the top
        openFile("main.typ")
        openFile("other.typ")
        tryVerify(() => linesFromEdges().top >= 3, 2000, "not flush with the edge: " + JSON.stringify(linesFromEdges()))
        openFile("main.typ")
    }
    // An animated slide: the same source on three pages, a line on the first only.
    readonly property string animated: "#set page(width: 16cm, height: 9cm)\n"
        + "#for i in range(1, 4) [\n#pagebreak(weak: true)\n== Title of the slide\n\n"
        + "#if i == 1 [Only on the first.]\n\nShared line one.\n\nShared line two.\n]\n"
    function caretOn(position, page) { return Workspace.carets.caretNear(editor.path, position, page) }
    // A click on the third copy: the cursor is on that copy, the view keeps still, and Down goes
    // to the next line of that copy (not to the first copy's).
    function test_animated_slides_click_and_down() {
        setText(animated, 0)
        tryVerify(() => preview.pageList.count === 3, 5000)
        const k = caretOn(at("Title of"), 2)
        compare(k.page, 2)
        toPage()
        clickPagePoint(2, k.x + 2, k.top + k.height / 2)
        tryCompare(preview.motion, "onPage", 2, 2000)
        const y = preview.pageList.contentY
        settle(300)
        compare(preview.pageList.contentY, y, "the view keeps still")
        press(Qt.Key_Down)
        verify(cursor() > at("Shared line one") - 1 && cursor() < after("Shared line one."), "the third copy's next line: " + cursor())
        compare(myCaret().page, 2)
        // My caret drawn on that copy only.
        const drawn = []
        for (let i = 0; i < 3; ++i) {
            const cursors = findChild(preview.pageList.itemAtIndex(i), "pageCursors")
            if (cursors.pageCarets.some(c => c.mine))
                drawn.push(i)
        }
        compare(drawn, [2])
    }
    // PgDown onto a copy: Down from there stays on it.
    function test_animated_slides_page_down_then_down() {
        setText(animated, 0)
        tryVerify(() => preview.pageList.count === 3, 5000)
        Workspace.settings.singlePage = true
        try {
            toPage()
            preview.showPage(0)
            press(Qt.Key_PageDown)
            press(Qt.Key_PageDown)
            tryCompare(preview, "shownPage", 2, 3000)
            press(Qt.Key_Down)
            compare(myCaret().page, 2, "still the third copy")
            verify(text().slice(cursor() - 3, cursor() + 3).indexOf("first") < 0, "not the first copy's line")
        } finally {
            Workspace.settings.singlePage = false
        }
    }
    // Arriving in the source in a call's parentheses, its parameters (asked for with Ctrl+Space)
    // are not offered at once (they would cover the code); a key pressed there brings them.
    function test_parameters_wait_after_arriving() {
        place(at("Small print") + 2) // text in a call's content (a slide's, say)
        press(Qt.Key_Space, Qt.ControlModifier)
        tryVerify(() => editor.paramCard.opened, 2000, "offered while there")
        toPage()
        win.toggleCursorSide()
        compare(win.cursorSide, "source")
        settle(300)
        verify(!editor.paramCard.opened, "not offered on arriving")
        press(Qt.Key_Right)
        tryVerify(() => editor.paramCard.opened, 2000, "offered once the cursor moves")
    }
    // A place chosen in the outline (or search) shows its slide one page at a time too.
    function test_outline_jump_in_single_page() {
        setText(doc.slice(0, doc.indexOf("#slide(")) + slides(8), 0)
        tryVerify(() => preview.pageList.count === 8, 5000)
        Workspace.settings.singlePage = true
        try {
            toPage()
            preview.showPage(0)
            settle(200)
            win.openFile("main.typ", at("#slide(title: [Slide 6]"), false, true) // as the outline does
            tryCompare(preview, "shownPage", 5, 3000)
            toSource()
            win.openFile("main.typ", at("#slide(title: [Slide 3]"), false, true)
            tryCompare(preview, "shownPage", 2, 3000, "from the source side too")
            tryVerify(() => cursor() === at("Slide 3]"), 2000, "the cursor on its title: " + cursor())
        } finally {
            Workspace.settings.singlePage = false
        }
    }
    // Ctrl+Home and Ctrl+End on the pages: the first slide's text and the last's (the source's
    // start is code that shows nothing).
    function test_ctrl_home_and_end_on_the_pages() {
        setText(doc.slice(0, doc.indexOf("#slide(")) + slides(6), 0)
        tryVerify(() => preview.pageList.count === 6, 5000)
        place(at("Point 3"))
        toPage()
        press(Qt.Key_End, Qt.ControlModifier)
        tryVerify(() => myCaret().page === 5, 2000, JSON.stringify(myCaret()))
        verify(myCaret().exact, "on its text")
        press(Qt.Key_Home, Qt.ControlModifier)
        tryVerify(() => myCaret().page === 0 && myCaret().exact, 2000, JSON.stringify(myCaret()))
        verify(preview.inView(myCaret(), 0), "shown")
    }
    // Leaving single-page view, the cursor stays on the copy of an animated slide shown.
    function test_animated_slides_leaving_single_page() {
        setText(animated, 0)
        tryVerify(() => preview.pageList.count === 3, 5000)
        Workspace.settings.singlePage = true
        try {
            toPage()
            preview.showPage(0)
            press(Qt.Key_PageDown)
            press(Qt.Key_PageDown)
            tryCompare(preview, "shownPage", 2, 3000)
        } finally {
            Workspace.settings.singlePage = false
        }
        settle(300)
        compare(myCaret().page, 2, "the copy shown")
        verify(preview.inView(myCaret(), 0), "and in view")
    }
    // A click or a drag in the grey around the pages does nothing.
    function test_presses_off_the_pages() {
        const l = preview.pageList
        const area = preview.pageMouseArea
        place(at("Third point", 3))
        toPage()
        preview.zoom = 0.5 // room beside the pages
        try {
            settle(300)
            const sheet = l.itemAtIndex(0).sheetItem
            const left = sheet.mapToItem(area, 0, 0)
            const before = cursor()
            mouseClick(area, left.x - 10, left.y + 40)
            settle(150)
            compare(cursor(), before, "beside a page")
            Workspace.settings.singlePage = true
            settle(300)
            const shown = preview.shownPage
            const item = l.itemAtIndex(shown)
            const below = item.sheetItem.mapToItem(area, item.sheetItem.width / 2, item.height + 30)
            verify(below.y < area.height, "room below the page")
            mouseClick(area, below.x, below.y)
            settle(150)
            compare(cursor(), before, "below the page, one at a time")
            compare(preview.shownPage, shown, "the same page")
            mouseDrag(area, below.x, below.y, 60, 20)
            settle(150)
            verify(!editor.hasSelection, "no selection from a drag there")
            compare(preview.shownPage, shown)
        } finally {
            Workspace.settings.singlePage = false
            preview.zoom = 1
        }
    }
    property int shownNow: preview ? shownPage() + 0 * preview.pageList.contentY : -1
}
