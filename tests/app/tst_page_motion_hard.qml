import QtQuick
import QtTest
import Typstuff

// PG-02, PG-03, PG-06, PG-07, CU-09, CP-13: the keys on the pages through what real documents
// have: a table across pages with a repeated header inside a figure, label links in cells, an
// image figure, an included file, display math, footnotes and text beyond ASCII.
AppCase {
    name: "PageMotionHard"

    function rows() {
        let r = ""
        for (let i = 1; i <= 70; ++i)
            r += "    [R" + i + "], [cell #link(<goal>)[L" + i + "] text], [$x_" + i + "$],\n"
        return r
    }
    readonly property string mainText: "#set heading(numbering: \"1.\")\n"
        + "#show figure: set block(breakable: true)\n= Start <start>\n\n"
        + "Café naïve — Poincaré inequality, see @goal.\n\n"
        + "#figure(\n  align(center)[#table(\n    columns: 3,\n"
        + "    table.header([Head A], [Head B], [Head C]),\n" + rows() + "  )],\n"
        + "  caption: [The big table],\n)\n\n"
        + "After the table.\n\n"
        + "#figure(image(\"images/pixel.png\", width: 30%), caption: [A picture])\n\n"
        + "Before include.\n\n#include \"notes.typ\"\n\nAfter include.\n\n"
        + "$ x = (a + b) / (c + d) + mat(1, 2; 3, 4) $\n\n"
        + "Footnote here#footnote[The note.] and on.\n\n== Goal <goal>\n\nThe end.\n"
    readonly property string notesText: "Included first line.\n\nIncluded second paragraph.\n"

    function initTestCase() {
        openProject({ "main.typ": mainText, "notes.typ": notesText }, "main.typ", false,
                    { "images/pixel.png": "pixel.png" })
        verify(Workspace.diagnostics.filter(d => d.error).length === 0, JSON.stringify(Workspace.diagnostics))
        verify(preview.pageList.count >= 3, "the table spans pages: " + preview.pageList.count)
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        if (editor.path !== "main.typ")
            openFile("main.typ")
        setText(mainText, 0)
        toPage()
    }
    function lensOpen() { return preview.mathLens.isOpen }
    function rank(c) { return c.page * 10000 + c.top }

    // Down from the top reaches the end, always lower on the pages, through the table across
    // its pages, into the included file and out of it.
    function test_down_through_the_document() {
        place(at("Start"))
        let last = rank(myCaret())
        let visitedNotes = false
        let rowsSeen = 0
        for (let i = 0; i < 260 && !(editor.path === "main.typ" && cursor() >= at("The end")); ++i) {
            const before = editor.path + ":" + cursor()
            press(Qt.Key_Down)
            if (lensOpen()) {
                press(Qt.Key_Down)
                continue
            }
            if (editor.path === "notes.typ")
                visitedNotes = true
            const now = editor.path + ":" + cursor()
            verify(now !== before, "Down moves on from " + before + " "
                   + JSON.stringify(text().slice(cursor() - 8, cursor() + 8)))
            const c = myCaret()
            verify(c !== null, "a caret at " + now)
            verify(rank(c) > last, "Down goes lower from " + before + " to " + now)
            last = rank(c)
            if (editor.path === "main.typ" && /\[R\d+\]/.test(text().slice(cursor() - 4, cursor() + 4)))
                ++rowsSeen
        }
        verify(visitedNotes, "Down went through the included file")
        compare(editor.path, "main.typ")
        verify(cursor() >= at("The end"), "Down reaches the end, at " + cursor())
        verify(rowsSeen >= 60, "Down visits the table's rows: " + rowsSeen)
    }

    function test_up_through_the_document() {
        place(at("The end"))
        let last = rank(myCaret())
        for (let i = 0; i < 260 && !(editor.path === "main.typ" && cursor() <= after("Start")); ++i) {
            const before = editor.path + ":" + cursor()
            press(Qt.Key_Up)
            if (lensOpen()) {
                press(Qt.Key_Up)
                continue
            }
            const now = editor.path + ":" + cursor()
            verify(now !== before, "Up moves on from " + before)
            const c = myCaret()
            verify(c !== null && rank(c) < last, "Up goes higher from " + before + " to " + now)
            last = rank(c)
        }
        compare(editor.path, "main.typ")
        verify(cursor() <= after("Start"), "Up reaches the start, at " + cursor())
    }

    // Through every cell of the table with Right, never stuck, the caret moving each time.
    function test_right_through_the_table() {
        place(at("Head A"))
        const end = at("caption: [The big")
        let stuck = 0
        for (let i = 0; i < 2000 && cursor() < end; ++i) {
            const before = cursor()
            press(Qt.Key_Right)
            if (lensOpen())
                continue
            stuck = cursor() === before ? stuck + 1 : 0
            verify(stuck < 2, "Right moves on from " + before + " "
                   + JSON.stringify(text().slice(before - 8, before + 8)))
            verify(cursor() >= before, "Right never goes back from " + before)
        }
        verify(cursor() >= end, "Right gets through the table")
    }
    function test_left_through_the_table() {
        place(at("The big table"))
        const start = at("Head A")
        let stuck = 0
        for (let i = 0; i < 2000 && cursor() > start; ++i) {
            const before = cursor()
            press(Qt.Key_Left)
            if (lensOpen())
                continue
            stuck = cursor() === before ? stuck + 1 : 0
            verify(stuck < 2, "Left moves on from " + before + " "
                   + JSON.stringify(text().slice(before - 8, before + 8)))
        }
        verify(cursor() <= start, "Left gets back through the table")
    }

    // The header repeated on the next page: Down from the last row of the first page goes on to
    // the next page (the repeated header or the next row), never back up.
    function test_down_across_the_page_break_in_the_table() {
        place(at("[R1]", 1))
        let page = myCaret().page
        for (let i = 0; i < 80 && myCaret().page === page; ++i)
            press(Qt.Key_Down)
        verify(myCaret().page === page + 1, "on the next page")
        const t = text().slice(cursor() - 8, cursor() + 8)
        verify(/Head|R\d+/.test(t), "on the header or a row: " + t)
        press(Qt.Key_Down)
        verify(myCaret().page === page + 1, "Down stays on the new page")
    }

    // Shift+Down selects within the file: at the include's edge it stops.
    function test_shift_down_stops_at_the_included_file() {
        place(at("A picture"))
        for (let i = 0; i < 6; ++i)
            press(Qt.Key_Down, Qt.ShiftModifier)
        compare(editor.path, "main.typ", "a selection does not cross into another file")
        verify(editor.hasSelection, "the selection reaches the line before the include")
        verify(editor.selectionEnd <= at("#include"), "and stops there: " + editor.selectionEnd)
        compare(editor.selectionStart, at("A picture"))
    }
    // Down into the included file and Up out of it.
    function test_into_and_out_of_the_included_file() {
        place(at("Before include"))
        press(Qt.Key_Down)
        tryCompare(editor, "path", "notes.typ")
        tryVerify(() => cursor() <= notesText.indexOf("Included first") + 22, 2000, "on its first line")
        press(Qt.Key_Up)
        tryCompare(editor, "path", "main.typ")
        verify(cursor() >= at("Before include") && cursor() <= after("Before include"),
               "back on the line before: " + cursor())
    }

    // Text beyond ASCII: each Right a character (UTF-16), the caret moving.
    function test_right_over_accented_letters() {
        place(at("Café"))
        for (let i = 0; i < 10; ++i) {
            const before = cursor()
            const x = myCaret().x
            press(Qt.Key_Right)
            compare(cursor(), before + 1, "one character at " + before)
            verify(myCaret().x > x, "the caret moves right at " + before)
        }
    }

    // PG-06, CU-09: PgDown a screen down, the pages following, and back up.
    function test_page_down_and_up() {
        place(at("Head A"))
        const y0 = preview.pageList.contentY
        const c0 = myCaret()
        press(Qt.Key_PageDown)
        verify(preview.pageList.contentY > y0, "the view went down")
        const c1 = myCaret()
        verify(rank(c1) > rank(c0), "the cursor went down with it")
        verify(preview.inView(c1, 0), "the cursor is in view")
        press(Qt.Key_PageUp)
        verify(rank(myCaret()) < rank(c1), "PgUp goes back up")
        verify(preview.inView(myCaret(), 0), "the cursor is in view")
    }
    function test_shift_page_down_selects() {
        place(at("Head A"))
        press(Qt.Key_PageDown, Qt.ShiftModifier)
        verify(editor.hasSelection, "Shift+PgDown selects")
        compare(editor.selectionStart, at("Head A"))
    }
    // A screen down that ends in the gap between two pages: the cursor goes to the next page.
    // The view's height depends on the dock's (held from earlier tests), so the view is made as
    // tall as puts a line of the table a screen (PgDown's 0.85 of it) above the gap's middle.
    function test_page_down_into_the_gap_between_pages() {
        const list = preview.pageList
        const first = list.itemAtIndex(0)
        const from = at("Head A")
        const c = caretOf(from)
        compare(c.page, 0, "the table starts on the first page")
        const line = first.y + (c.top + c.height / 2) * first.pageScale
        const wanted = (first.y + first.height + list.spacing / 2 - line) / 0.85
        const height = win.height
        try {
            place(from) // first: the dock's tool for the table takes its height
            // The dock's tool is as tall as a share of the view allows: a few rounds settle it.
            for (let i = 0; i < 4 && Math.abs(list.height - wanted) >= 1; ++i) {
                win.height += wanted - list.height
                settle(500)
            }
            verify(Math.abs(list.height - wanted) < 1, "the view's height: " + list.height + ", not " + wanted)
            compare(cursor(), from)
            press(Qt.Key_PageDown, Qt.ShiftModifier)
            verify(editor.hasSelection, "the cursor moved, selecting")
            compare(myCaret().page, 1, "onto the next page")
        } finally {
            win.height = height
        }
    }
    // CU-09: the pages follow the cursor moving down past the view's edge.
    function test_pages_follow_the_cursor() {
        place(at("Head A"))
        for (let i = 0; i < 40; ++i) {
            press(Qt.Key_Down)
            verify(preview.inView(myCaret(), 0), "in view after " + (i + 1) + " presses")
        }
    }
    // Typing at the bottom of the view keeps the caret in view.
    // Home on a heading: at the start of its text (after `== `) on both sides.
    function test_home_on_a_heading() {
        place(at("Goal <goal>", 2))
        press(Qt.Key_Home)
        compare(cursor(), at("Goal <goal>"), "after the heading's marker")
    }
    function test_home_end_in_a_table_cell() {
        place(at("[cell #link", 3))
        press(Qt.Key_End)
        const endC = myCaret()
        press(Qt.Key_Home)
        verify(myCaret().x < endC.x, "Home is left of End in a table row")
        // The same row: End's caret (after the row's last cell, math) and Home's (text) are of
        // different heights, so their tops differ; they overlap on the row.
        const home = myCaret()
        verify(home.top < endC.top + endC.height && endC.top < home.top + home.height,
               "the same row: " + JSON.stringify([home, endC]))
    }
    // Inside long code with no text within reach (a table's arguments), Left and Right still
    // move, a character at a time, rather than stick.
    function test_arrows_move_in_long_code() {
        editor.replaceRange(at("    columns: 3,"), after("    columns: 3,"),
                            "    columns: 3,\n    align: (left, left, left, center, right, left, left, left, center, right),")
        settle()
        const start = at("center, right),")
        place(start)
        press(Qt.Key_Left)
        verify(cursor() < start, "Left moved from code: " + cursor())
        place(start)
        press(Qt.Key_Right)
        verify(cursor() > start, "Right moved from code: " + cursor())
    }
}
