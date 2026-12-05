import QtQuick
import QtTest
import Typstuff

// Phase 5 of docs/latex-plan.md (M2): the shared cursor over a LaTeX project, placed from
// PhiTeX's glyph origins. Carets following the source (CU-02), in code (CU-03), a space on
// (CU-04), clicks and Ctrl+clicks to the source (CU-06, CU-07), revealing it (CU-08), the pages
// following (CU-09), selections (CU-10), math (CU-11), stale pages (CU-12), typing ahead of the
// build (CU-13), and their speed (PF-03, PF-04). Only in a build with LaTeX's engine (TYPSTUFF_LATEX).
AppCase {
    name: "LatexCursor"

    readonly property string doc: {
        let filler = ""
        for (let i = 0; i < 150; ++i)
            filler += "Paragraph " + i + " of the filler, which goes on for a while to fill a line or two of the page.\n\n"
        return "\\documentclass{article}\n\\begin{document}\n\\section{Cursor}\n"
               + "Click here, please, and there.\n\n"
               + "A second paragraph with a \\textbf{bold word} in it.\n\n"
               + "\\[ \\sum_{i=1}^{n} x_i^2 = \\frac{a+b}{c} \\]\n\n"
               + filler + "\\end{document}\n"
    }

    function initTestCase() {
        if (!AppTest.hasLatexEngine())
            return
        launch()
        folder = AppTest.makeProject({ "main.tex": doc })
        verify(Workspace.openFolder(folder), "the project opens")
        tryCompare(Workspace, "mainFile", "main.tex", 5000)
        tryVerify(() => preview.pageList.count > 3, 60000, "the pages: " + Workspace.compileStatus)
        tryVerify(() => editor.path === "main.tex", 5000)
    }
    function init() {
        if (!AppTest.hasLatexEngine())
            skip("this build has no LaTeX engine")
        if (text() !== doc) {
            setText(doc, 0)
            tryVerify(() => Workspace.compileStatus.startsWith("Compiled in"), 20000, Workspace.compileStatus)
        }
        preview.pageList.contentY = preview.pageList.originY - preview.pageList.topMargin
        settle(100)
    }
    function nearly(a, b) { return Math.abs(a - b) < 0.01 }

    // CU-02
    function test_the_caret_follows_the_source_cursor() {
        toSource()
        place(at("please"))
        const first = myCaret()
        verify(first !== null && first.exact && first.page === 0, JSON.stringify(first))
        place(at("please", 3))
        const later = myCaret()
        verify(later.x > first.x && nearly(later.top, first.top), "on along the line: " + JSON.stringify([first, later]))
    }
    // CU-03: in a command, faded at the text it shows next.
    function test_a_caret_in_code_is_faded_at_the_next_text() {
        toSource()
        place(at("\\textbf", 3))
        const c = myCaret()
        verify(c !== null && !c.exact, "faded: " + JSON.stringify(c))
        verify(nearly(c.x, caretOf(at("bold word")).x), "at the bold word")
    }
    // CU-04
    function test_a_trailing_space_moves_the_caret_on() {
        toSource()
        const end = caretOf(after("and there."))
        place(after("and there."))
        typeRaw(" ")
        tryVerify(() => Workspace.compileStatus.startsWith("Compiled in"), 10000)
        caretSettled()
        const c = myCaret()
        verify(c.exact && c.x > end.x + 1 && nearly(c.top, end.top), "a space on: " + JSON.stringify([end, c]))
    }

    // CU-06: the cursor goes there, the pages become active, the pages do not jump.
    function test_a_click_puts_the_cursor_there_data() {
        return [
            { tag: "word start", needle: "here", offset: 0 },
            { tag: "word middle", needle: "please", offset: 3 },
            { tag: "bold", needle: "bold word", offset: 2 },
            { tag: "heading", needle: "Cursor}", offset: 2 },
            { tag: "filler", needle: "Paragraph 3 of", offset: 4 },
        ]
    }
    function test_a_click_puts_the_cursor_there(data) {
        const y = preview.pageList.contentY
        clickPage(at(data.needle, data.offset))
        cursorIs(at(data.needle, data.offset), "clicked " + data.tag)
        compare(win.cursorSide, "page")
        compare(preview.pageList.contentY, y, "the pages keep still")
    }
    // CU-07
    function test_ctrl_click_makes_the_source_active() {
        toPage()
        clickPage(at("please", 2), Qt.ControlModifier)
        cursorIs(at("please", 2), "Ctrl+click")
        compare(win.cursorSide, "source")
    }
    // A macro's output (the section's number) is a place aside: in its call.
    function test_a_click_on_a_sections_number_finds_its_call() {
        const heading = caretOf(at("Cursor}"))
        const found = Workspace.carets.positionAt(heading.page, heading.x - 12, heading.top + heading.height / 2)
        compare(found.path, "main.tex")
        verify(found.position >= at("\\section") && found.position <= at("Cursor}"), JSON.stringify(found))
    }

    // CU-09: the pages follow the cursor moving down past the view's edge.
    function test_the_pages_follow_the_cursor() {
        toPage()
        place(at("Paragraph 3 of"))
        for (let i = 0; i < 40; ++i) {
            press(Qt.Key_Down)
            verify(preview.inView(myCaret(), 0), "in view after " + (i + 1) + " presses: " + JSON.stringify(myCaret()))
        }
        verify(cursor() > at("Paragraph 10 of"), "moved down: " + cursor())
    }

    // CU-08: revealing the cursor far down scrolls the pages to it.
    function test_reveal_scrolls_to_the_cursor() {
        toSource()
        place(at("Paragraph 140 of"))
        win.menuAction("reveal")
        settle(200)
        compare(win.cursorSide, "page")
        tryVerify(() => preview.inView(myCaret(), 8), 3000, "the caret is in view: " + JSON.stringify(myCaret()))
    }

    // CU-10: a selection in the source is drawn on the pages, over the lines it covers.
    function test_a_selection_shows_on_the_pages() {
        toSource()
        place(at("Click"))
        press(Qt.Key_Right, Qt.ShiftModifier, 5)
        tryVerify(() => Workspace.carets.selections.some(s => s.mine), 2000, "my selection on the pages")
        const area = Workspace.carets.selections.find(s => s.mine)
        const start = caretOf(at("Click"))
        verify(Math.abs(area.x - start.x) < 0.5 && area.width > 5, JSON.stringify([area, start]))
        const two = Workspace.carets.areasOf("main.tex", at("please"), at("bold word"))
        verify(two.length >= 2, "over two paragraphs: " + JSON.stringify(two))
        press(Qt.Key_Escape)
    }

    // CU-11: carets inside display math, on its glyphs' edges, on one page.
    function test_carets_inside_math() {
        toSource()
        const inside = [at("x_i") , at("x_i", 2), at("{a+b}", 1), at("{a+b}", 3), at("{c}", 1)]
        let page = -1
        for (const p of inside) {
            place(p)
            const c = myCaret()
            verify(c !== null && c.exact, "a caret on a glyph at " + p + ": " + JSON.stringify(c))
            if (page >= 0)
                compare(c.page, page, "the same page")
            page = c.page
        }
        verify(caretOf(at("{a+b}", 1)).top < caretOf(at("{c}", 1)).top, "the numerator over the denominator")
    }

    // CU-13: typing at a paragraph's end faster than the builds, my caret stays on its line.
    function test_typing_ahead_keeps_the_caret_on_its_line() {
        toPage()
        place(after("and there."))
        const line = myCaret().top
        let tops = []
        const watch = () => { const c = myCaret(); if (c) tops.push(c.top) }
        Workspace.carets.caretsChanged.connect(watch)
        try {
            for (const letter of " More")
                typeRaw(letter)
            tryVerify(() => Workspace.compileStatus.startsWith("Compiled in")
                      && caretOf(cursor()).exact && Workspace.carets.typedAhead.text === undefined, 10000)
            caretSettled()
        } finally {
            Workspace.carets.caretsChanged.disconnect(watch)
        }
        verify(tops.length > 0)
        verify(tops.every(t => nearly(t, line)), "never another line: " + JSON.stringify(tops) + " vs " + line)
    }

    // CU-12: a build that stops with no pages (a missing file) leaves the last pages, out of
    // date: what they lack is typed ahead, and my caret stays where it was in what they show.
    function test_a_build_with_no_pages_leaves_them_stale() {
        toSource()
        place(after("and there."))
        const line = myCaret().top
        const pages = preview.pageList.count
        typeRaw(" \\input{nosuchfile} Ahead")
        tryVerify(() => Workspace.errorCount > 0, 20000, "the build stops: " + JSON.stringify(Workspace.diagnostics))
        compare(preview.pageList.count, pages, "the last pages stay")
        tryVerify(() => (Workspace.carets.typedAhead.text ?? "").indexOf("Ahead") >= 0, 3000,
                  "what they lack: " + JSON.stringify(Workspace.carets.typedAhead))
        const c = myCaret()
        verify(c !== null && nearly(c.top, line), "my caret stays on its line: " + JSON.stringify(c))
        setText(doc, 0)
        tryVerify(() => Workspace.errorCount === 0 && Workspace.carets.typedAhead.text === undefined, 20000)
    }

    // PF-03
    function test_caret_placement_is_quick() {
        const position = at("Paragraph 120 of")
        const t0 = Date.now()
        for (let i = 0; i < 50; ++i)
            caretOf(position + (i % 10))
        const each = (Date.now() - t0) / 50
        verify(each < 30, "a caret took " + each + " ms")
    }
    // PF-04
    function test_a_selection_across_pages_is_quick() {
        const t0 = Date.now()
        const areas = Workspace.carets.areasOf("main.tex", at("Paragraph 20 of"), at("Paragraph 90 of"))
        const elapsed = Date.now() - t0
        verify(new Set(areas.map(a => a.page)).size >= 2, "across pages: " + JSON.stringify(areas))
        verify(elapsed < 300, "the selection took " + elapsed + " ms")
    }
}
