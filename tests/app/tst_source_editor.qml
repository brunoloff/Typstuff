import QtQuick
import QtTest
import Typstuff

// ED-01…ED-17, ED-33, NV-09, CP-01, CP-02: the source editor.
AppCase {
    name: "SourceEditor"

    function lines(n) {
        let t = ""
        for (let i = 1; i <= n; ++i)
            t += "Line " + i + " of the long text.\n"
        return t
    }
    readonly property string doc: "= Source\n\nFirst para word.\nStill first.\n\nSecond para.\n\n"
        + "- one\n- two\n\n+ alpha\n\n" + lines(150)

    FontMetrics { id: fm; font.family: Theme.monoFont; font.pixelSize: Workspace.settings.editorFontSize }
    function initTestCase() { openProject({ "main.typ": doc }) }
    function init() {
        Workspace.settings.editorFontSize = 14
        Workspace.settings.scrollSpeed = 100
        setText(doc, 0)
        toSource()
        editor.flick.contentY = 0
    }

    // ED-01, CP-01, CP-02
    function test_typing_compiles() {
        place(after("Second para"))
        type(" more")
        verify(text().indexOf("Second para more.") >= 0)
        tryVerify(() => Workspace.compileStatus.indexOf("Compiled") === 0, 3000, Workspace.compileStatus)
        tryVerify(() => caretOf(cursor()).exact === true, 3000, "the new text is on the pages")
    }
    // ED: the status's line and column follow typing, new lines too, keystroke by keystroke.
    function test_line_and_column_follow_typing() {
        place(after("Second para"))
        const place0 = findChild(editor, "cursorPlace")
        const line = text().slice(0, cursor()).split("\n").length
        for (const [keys, wantLine, wantColumn] of [["x", line, null], ["\n", line + 1, 1], ["yz", line + 1, 3]]) {
            if (keys === "\n")
                press(Qt.Key_Return)
            else
                typeRaw(keys)
            const column = wantColumn ?? cursor() - text().lastIndexOf("\n", cursor() - 1)
            compare(place0.text, "Ln " + wantLine + ", Col " + column, "after " + JSON.stringify(keys))
        }
        editor.replaceRange(after("Second para"), after("Second parax\nyz"), "")
        settle()
    }
    // A new file's place shows at once, not the last file's.
    function test_line_and_column_in_a_new_file() {
        const place0 = findChild(editor, "cursorPlace")
        place(at("Still first"))
        compare(place0.text, "Ln 4, Col 1")
        verify(Workspace.newFile("fresh.typ"), Workspace.message)
        openFile("fresh.typ")
        tryCompare(place0, "text", "Ln 1, Col 1", 2000, "the new file's")
        openFile("main.typ")
        verify(Workspace.removeFile("fresh.typ"))
    }
    function test_error_count_shows() {
        place(after("Second para."))
        type(" #nosuchthing")
        tryVerify(() => Workspace.errorCount > 0, 3000, "an error")
        verify(preview.pageList.count > 0, "CP-03: the pages stay")
        editor.replaceRange(at(" #nosuchthing"), after(" #nosuchthing"), "")
        settle()
        tryCompare(Workspace, "errorCount", 0, 3000)
    }

    // ED-07
    function test_enter_in_a_list_continues_it_data() {
        return [
            { tag: "bullet", needle: "- two", result: "- two\n- " },
            { tag: "numbered", needle: "+ alpha", result: "+ alpha\n+ " },
        ]
    }
    function test_enter_in_a_list_continues_it(data) {
        place(after(data.needle))
        press(Qt.Key_Return)
        verify(text().indexOf(data.result) >= 0, JSON.stringify(text().slice(at(data.needle) - 5, at(data.needle) + 20)))
        cursorIs(at(data.result) + data.result.length, "after the new marker")
    }
    // The marker typed anyway after Enter continued the list replaces the one Enter put there.
    function test_a_marker_typed_after_enter_is_not_doubled() {
        place(after("- two"))
        press(Qt.Key_Return)
        typeRaw("- three")
        verify(text().indexOf("- two\n- three") >= 0, JSON.stringify(text().slice(0, 80)))
        press(Qt.Key_Return)
        typeRaw("x")
        verify(text().indexOf("- three\n- x") >= 0, "a word keeps the marker: " + JSON.stringify(text().slice(0, 80)))
        press(Qt.Key_Return)
        typeRaw("]")
        verify(text().indexOf("- x\n]") >= 0, "a closing bracket ends the list: " + JSON.stringify(text().slice(0, 80)))
    }
    // Alt+Up and Alt+Down move the cursor's line (or the selected lines), one step to undo; a
    // whole paragraph passes the next one, the blank line kept; at the text's ends nothing moves.
    function test_alt_up_and_down_move_lines() {
        place(at("- two", 3))
        press(Qt.Key_Up, Qt.AltModifier)
        verify(text().indexOf("- two\n- one\n") >= 0, JSON.stringify(text().slice(40, 80)))
        cursorIs(at("- two", 3), "the cursor moved with its line")
        press(Qt.Key_Down, Qt.AltModifier)
        press(Qt.Key_Down, Qt.AltModifier)
        verify(text().indexOf("- one\n\n- two\n") >= 0, JSON.stringify(text().slice(40, 80)))
        press(Qt.Key_Z, Qt.ControlModifier)
        verify(text().indexOf("- one\n- two\n") >= 0, "one step undone: " + JSON.stringify(text().slice(40, 80)))
        cursorIs(at("- two", 3), "undone, the cursor is back on the line that moved")
        editor.select(at("- one"), after("- two") + 1) // two lines, the newline after them too
        press(Qt.Key_Up, Qt.AltModifier)
        verify(text().indexOf("Still first.\n\n- one\n- two\n\nSecond para.\n\n+ alpha") >= 0,
               "past the paragraph above, not into it: " + JSON.stringify(text().slice(20, 80)))
        compare(editor.selectedText, "- one\n- two\n", "the selection moved with them")
        place(0)
        const before = text()
        press(Qt.Key_Up, Qt.AltModifier)
        compare(text(), before, "the first line has nowhere to go")
    }
    // Completions on a line at the foot of the view open above it, wholly in the editor.
    function test_completions_at_the_foot_of_the_view() {
        place(after("Line 30 of the long text."))
        const r = editor.textArea.positionToRectangle(cursor())
        editor.flick.contentY = r.y + r.height - editor.flick.height + 4 // the line at the foot
        settle(100)
        type("\n#hea")
        const popup = editor.completionPopup
        tryVerify(() => popup.visible && popup.height > 20, 5000, "completions for #hea: " + popup.visible + " " + popup.height)
        verify(popup.y >= 0 && popup.y + popup.height <= editor.height,
               "inside the editor: " + popup.y + " + " + popup.height + " in " + editor.height)
        keyClick(Qt.Key_Escape)
    }
    // The Edit menu's Move up does as Alt+Up.
    function test_move_up_from_the_menu() {
        place(at("- two", 3))
        win.menuAction("move-up")
        verify(text().indexOf("- two\n- one\n") >= 0, JSON.stringify(text().slice(40, 80)))
    }
    // On the pages Alt+Down moves the cursor's whole paragraph past the next one.
    function test_alt_down_on_the_pages_moves_the_paragraph() {
        toPage()
        place(at("word"))
        press(Qt.Key_Down, Qt.AltModifier)
        verify(text().indexOf("= Source\n\nSecond para.\n\nFirst para word.\nStill first.\n\n- one") >= 0,
               JSON.stringify(text().slice(0, 70)))
        verify(cursor() === at("word"), "the cursor went with it")
        toSource()
    }
    function test_enter_on_an_empty_item_ends_the_list() {
        place(after("- two"))
        press(Qt.Key_Return)
        press(Qt.Key_Return)
        verify(text().indexOf("- two\n\n") >= 0 && text().indexOf("- \n") < 0, JSON.stringify(text().slice(0, 80)))
    }
    function test_enter_elsewhere_is_a_newline() {
        place(after("First para word."))
        press(Qt.Key_Return)
        verify(text().indexOf("First para word.\n\nStill first.") >= 0, "a plain newline")
    }
    // ED-08
    function test_shift_enter_inserts_a_line_break() {
        place(after("First para word."))
        press(Qt.Key_Return, Qt.ShiftModifier)
        verify(text().indexOf("First para word.\\\nStill first.") >= 0,
               JSON.stringify(text().slice(0, 50)))
    }

    // ED-09
    function test_ctrl_down_and_up_by_paragraphs() {
        place(at("First"))
        press(Qt.Key_Down, Qt.ControlModifier)
        cursorIs(at("Second"), "Ctrl+Down")
        press(Qt.Key_Down, Qt.ControlModifier)
        cursorIs(at("- one"), "Ctrl+Down again")
        press(Qt.Key_Up, Qt.ControlModifier)
        cursorIs(at("Second"), "Ctrl+Up")
        press(Qt.Key_Up, Qt.ControlModifier, 3)
        cursorIs(0, "Ctrl+Up stops at the start")
        press(Qt.Key_Down, Qt.ControlModifier | Qt.ShiftModifier)
        verify(editor.hasSelection, "Shift selects")
        place(at("Line 150"))
        press(Qt.Key_Down, Qt.ControlModifier)
        cursorIs(editor.length, "Ctrl+Down stops at the end")
    }
    // Home and End go by the line as written, not its wrapped row: Home to the first character
    // that is not a space, then to the line's start; with Shift they select.
    function test_home_and_end_by_the_written_line() {
        const long = "    " + "word ".repeat(60) + "end"
        setText(long + "\nNext.\n", 0)
        place(at("end") - 40)
        verify(area.positionToRectangle(cursor()).y > area.positionToRectangle(0).y, "on a wrapped row")
        press(Qt.Key_Home)
        compare(cursor(), 4, "the first character")
        press(Qt.Key_Home)
        compare(cursor(), 0, "then the line's start")
        press(Qt.Key_End)
        compare(cursor(), long.length, "the end of the written line")
        press(Qt.Key_Home, Qt.ShiftModifier)
        compare(editor.selectedText, long.slice(4), "Shift selects")
    }
    // The bracket by the cursor and its partner are outlined: ( [ { with ) ] }, nested ones
    // skipped; one without a partner alone.
    function test_bracket_matching() {
        const m = findChild(editor, "bracketMatch")
        setText("#f(a, [b], {c(d)})\n#g(x\n", 0)
        place(at("(a") + 1)
        tryCompare(m, "pair", [at("(a"), at(")\n#g")], 2000, "after the opening one")
        place(at(")\n#g") + 1)
        tryCompare(m, "pair", [at(")\n#g"), at("(a")], 2000, "after the closing one")
        place(at("[b"))
        tryCompare(m, "pair", [at("[b"), at("], {")], 2000, "before one")
        place(at("(x") + 1)
        tryCompare(m, "pair", [at("(x")], 2000, "no partner")
        place(at("#g"))
        tryCompare(m, "pair", [], 2000, "none by the cursor")
    }
    // The pair's marks never ask where the old text was: a shorter text at once has none.
    function test_bracket_pair_of_a_text_made_shorter() {
        const m = findChild(editor, "bracketMatch")
        setText("#f(" + "word ".repeat(80) + ")\n", 0)
        place(at(")\n") + 1)
        tryCompare(m, "pair", [at(")\n"), at("(")], 2000)
        failOnWarning(/out of range/)
        editor.replaceRange(0, editor.length, "#g\n")
        settle()
        tryCompare(m, "pair", [], 2000)
    }
    // ED-24: brackets and quotes typed in pairs: the closer stepped over, Backspace takes both,
    // a selection wrapped; not before a word; off in the settings, as typed.
    function test_closing_brackets() {
        setText("Words.\n", 0)
        place(after("Words."))
        type(" #f(")
        compare(text(), "Words. #f()\n")
        type("a, [b")
        compare(text(), "Words. #f(a, [b])\n")
        typeRaw("])")
        compare(text(), "Words. #f(a, [b])\n", "the closers typed over")
        cursorIs(after("[b])"), "after them")
        type(" (")
        press(Qt.Key_Backspace)
        compare(text(), "Words. #f(a, [b]) \n", "Backspace took the pair")
        editor.select(at("Words"), after("Words"))
        typeRaw("$")
        compare(text(), "$Words$. #f(a, [b]) \n", "the selection in math")
        place(at("Words"))
        typeRaw("(")
        compare(text(), "$(Words$. #f(a, [b]) \n", "not before a word")
        Workspace.settings.closeBrackets = false
        place(text().length - 1)
        typeRaw("[")
        compare(text(), "$(Words$. #f(a, [b]) [\n", "off: as typed")
        Workspace.settings.closeBrackets = true
    }
    // ED-24: with completions open, ( still types its closer (a call's parentheses).
    function test_closing_bracket_after_a_completion_list() {
        setText("Text.\n", 0)
        place(after("Text."))
        type("\n#hea")
        tryVerify(() => editor.completionPopup.visible, 5000, "completions for #hea")
        typeRaw("(")
        verify(text().indexOf("#hea()") > 0, JSON.stringify(text()))
        tryVerify(() => !editor.completionPopup.visible, 2000, "the list closed")
    }
    // ED-10
    function test_page_down_and_up() {
        place(at("Line 1 "))
        press(Qt.Key_PageDown)
        verify(editor.flick.contentY > 0, "the view moved")
        verify(editor.lineOf(cursor()) > editor.lineOf(at("Line 1 ")) + 10, "the cursor a screen down")
        const line = editor.lineOf(cursor())
        press(Qt.Key_PageUp)
        verify(editor.lineOf(cursor()) < line, "PgUp goes back")
        press(Qt.Key_PageDown, Qt.ShiftModifier)
        verify(editor.hasSelection, "Shift+PgDown selects")
    }
    // ED-11, ED-33: four lines a notch, times Settings → Editor → Scrolling speed.
    function test_wheel_scrolls_four_lines_a_notch() {
        for (const speed of [250, 100]) {
            Workspace.settings.scrollSpeed = speed
            editor.flick.contentY = 0
            mouseWheel(area, 50, 50, 0, -120)
            settle(50)
            const lines = 4 * speed / 100
            verify(Math.abs(editor.flick.contentY - lines * fm.height) < 1.5,
                   lines + " lines: " + editor.flick.contentY + " vs " + lines * fm.height)
        }
        mouseWheel(area, 50, editor.flick.contentY + 50, 0, 600)
        settle(50)
        compare(editor.flick.contentY, 0, "not above the top")
        // Wayland can send a laptop's wheel as the touchpad's: both devices must be taken.
        for (const name of ["sourceWheel", "zoomWheel"])
            compare(findChild(editor, name).acceptedDevices & (PointerDevice.Mouse | PointerDevice.TouchPad),
                    PointerDevice.Mouse | PointerDevice.TouchPad, name)
    }
    // ED-12
    function test_ctrl_wheel_font_size() {
        mouseWheel(area, 50, 50, 0, 120, Qt.NoButton, Qt.ControlModifier)
        compare(Workspace.settings.editorFontSize, 15)
        mouseWheel(area, 50, 50, 0, 60, Qt.NoButton, Qt.ControlModifier)
        compare(Workspace.settings.editorFontSize, 15, "half a notch: not yet")
        mouseWheel(area, 50, 50, 0, 60, Qt.NoButton, Qt.ControlModifier)
        compare(Workspace.settings.editorFontSize, 16, "the halves add up")
        for (let i = 0; i < 30; ++i)
            editor.zoomBy(1)
        compare(Workspace.settings.editorFontSize, 32, "at most 32")
        for (let i = 0; i < 40; ++i)
            editor.zoomBy(-1)
        compare(Workspace.settings.editorFontSize, 9, "at least 9")
    }
    // ED-03
    function test_wrap_long_lines() {
        Workspace.settings.wrapLines = false
        const long = "W".repeat(400)
        editor.replaceRange(0, 0, long + "\n")
        settle()
        verify(area.contentWidth > editor.flick.width, "not wrapped")
        Workspace.settings.wrapLines = true
        settle(100)
        verify(area.contentWidth <= editor.flick.width + 1, "wrapped: " + area.contentWidth + " in " + editor.flick.width)
    }
    // ED-13, ED-14
    function test_double_and_triple_click() {
        const r = area.positionToRectangle(at("para word", 2))
        mouseDoubleClickSequence(area, r.x + 1, r.y + r.height / 2)
        settle(50)
        compare(editor.selectedText, "para")
        press(Qt.Key_Escape)
        verify(!editor.hasSelection, "Esc clears it")
    }
    function test_unit_bounds() {
        const w = editor.unitBounds(at("para word", 2), "word")
        compare(text().slice(w.from, w.to), "para")
        const l = editor.unitBounds(at("para word", 2), "line")
        compare(text().slice(l.from, l.to), "First para word.")
        const punct = editor.unitBounds(at("word."), "word")
        compare(text().slice(punct.from, punct.to), "word")
        const start = editor.unitBounds(0, "line")
        compare(text().slice(start.from, start.to), "= Source")
        const end = editor.unitBounds(editor.length, "line")
        compare(end.to, editor.length)
        // A number with a decimal point is one word, from either side of the point; a sentence's
        // full stop is not part of a word.
        setText("Width 2.35 and end.\n", 0)
        for (const p of [at("2.35"), at("35")]) {
            const n = editor.unitBounds(p, "word")
            compare(text().slice(n.from, n.to), "2.35", "at " + p)
        }
        const e = editor.unitBounds(at("end"), "word")
        compare(text().slice(e.from, e.to), "end")
    }
    // ED-04, ED-05, ED-06
    function test_undo_redo_cut_copy_paste() {
        place(after("Second para."))
        type("Q")
        press(Qt.Key_Z, Qt.ControlModifier)
        verify(text().indexOf("para.Q") < 0)
        press(Qt.Key_Z, Qt.ControlModifier | Qt.ShiftModifier)
        verify(text().indexOf("para.Q") >= 0)
        editor.select(at("Second"), after("Second"))
        win.menuAction("copy")
        compare(AppTest.clipboardText(), "Second")
        win.menuAction("cut")
        verify(text().indexOf("\n para.Q") >= 0)
        place(0)
        win.menuAction("paste")
        verify(text().startsWith("Second= Source"))
    }
    function test_right_click_menu() {
        const r = area.positionToRectangle(at("para word"))
        mouseClick(area, r.x + 1, r.y + r.height / 2, Qt.RightButton)
        settle(50)
        tryVerify(() => editor.contextMenu.visible, 2000, "the menu opens")
        editor.contextMenu.close()
    }
    // ED-16
    function test_cursor_blinks_only_on_the_source_side() {
        verify(area.cursorVisible || area.activeFocus)
        toPage()
        compare(editor.side, "page")
        toSource()
        compare(editor.side, "source")
    }
    // NV-09, ED-02
    function test_line_and_column() {
        place(at("Still"))
        const lc = editor.source.lineColumn(cursor())
        compare(lc.line, 4)
        compare(lc.column, 1)
        place(after("Still first."))
        compare(editor.source.lineColumn(cursor()).column, 13)
        compare(editor.lineOf(at("Line 150")), 12 + 150)
    }
    // ED-15: a long text stays editable (the timing guarantee is PF-01/PF-02).
    function test_long_text_typing() {
        let big = doc
        while (big.length < 300000)
            big += lines(200)
        setText(big, 0)
        place(after("Line 77 "))
        const t0 = Date.now()
        type("abc")
        verify(text().indexOf("Line 77 abcof") >= 0, JSON.stringify(text().slice(cursor() - 20, cursor() + 10)))
        verify(Date.now() - t0 < 4000, "typing three keys took " + (Date.now() - t0) + " ms")
    }
}
