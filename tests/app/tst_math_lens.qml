import QtQuick
import QtTest
import Typstuff

// ML-01…ML-13, CU-11, CU-12: the math lens over equations on the pages.
AppCase {
    name: "MathLens"

    readonly property string doc: "= Math\n\nInline $a + b$ here and on.\n\nNext line of text.\n\n"
        + "$ sum_(i=1)^n x_i / (y + 2) $ <eq>\n\nAfter display.\n"
    readonly property var lens: preview ? preview.mathLens : null
    readonly property var view: lens ? lens.lensItem : null

    function initTestCase() { openProject({ "main.typ": doc }) }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        setText(doc, 0)
        place(at("Next"))
        toPage()
    }
    function openInline(offset) {
        place(at("$a + b$", offset === undefined ? 2 : offset))
        tryVerify(() => lens.isOpen, 2000, "the lens opens")
        tryVerify(() => view.hasFocus, 2000, "the lens has the keyboard")
    }

    // ML-01
    function test_opens_with_the_equation_data() {
        return [
            { tag: "inline after $", needle: "$a + b$", offset: 1, eq: "$a + b$" },
            { tag: "inline middle", needle: "$a + b$", offset: 3, eq: "$a + b$" },
            { tag: "inline before closing $", needle: "$a + b$", offset: 6, eq: "$a + b$" },
            { tag: "display", needle: "sum_", offset: 2, eq: "$ sum_(i=1)^n x_i / (y + 2) $" },
        ]
    }
    // The lens shows what is between the dollars.
    function test_opens_with_the_equation(data) {
        place(at(data.needle, data.offset))
        tryVerify(() => lens.isOpen, 2000, "the lens opens")
        compare(view.text, data.eq.slice(1, -1))
        compare(view.cursorPosition, cursor() - at(data.eq) - 1, "the lens's cursor is the editor's")
    }
    function test_closed_outside_equations_data() {
        return [
            { tag: "before inline", needle: "$a + b$", offset: 0 },
            { tag: "after inline", needle: "$a + b$", offset: 7 },
            { tag: "text", needle: "Next", offset: 2 },
            { tag: "after display", needle: "After", offset: 0 },
        ]
    }
    function test_closed_outside_equations(data) {
        place(at(data.needle, data.offset))
        settle(100)
        verify(!lens.isOpen, "no lens")
    }
    function test_source_side_has_no_lens() {
        toSource()
        place(at("$a + b$", 2))
        verify(!lens.isOpen)
    }

    // ML-02, ML-03
    // The lens is in the dock along the bottom: the page opens no gap for it.
    function test_display_math_edits_in_the_dock() {
        place(at("sum_", 1))
        tryVerify(() => lens.isOpen, 2000)
        verify(lens.block)
        compare(lens.gapPage, -1, "no gap in the page")
        tryCompare(preview.pageDock, "showing", "math", 2000)
        verify(lens.lensItem.visible && lens.lensItem.parent === preview.pageDock.toolArea, "the source in the dock")
    }
    function test_inline_math_floats() {
        openInline()
        verify(!lens.block)
        compare(lens.gapPage, -1, "no gap for inline math")
    }

    // ML-04
    function test_typing_in_the_lens() {
        openInline(6)
        type("+c")
        verify(text().indexOf("$a + b+c$") >= 0, JSON.stringify(text()))
        compare(view.text, "a + b+c")
        cursorIs(at("$a + b+c$", 8), "the editor's cursor follows the lens")
        verify(lens.isOpen, "still open")
    }

    // Undo and redo in the lens are the document's: the source's undo afterwards goes on from
    // there (the lens's own undo came back as a new edit, which undo then took back).
    // A letter selected with Shift+Right is replaced by what is typed.
    function test_typing_over_a_selection_in_the_lens() {
        openInline(1) // before "a"
        keyClick(Qt.Key_Right, Qt.ShiftModifier)
        keyClick("X")
        tryVerify(() => text().indexOf("$X + b$") >= 0, 2000, JSON.stringify(text().slice(0, 40)))
    }
    function test_undo_in_the_lens_is_the_documents() {
        openInline(6)
        typeRaw("+q")
        compare(view.text, "a + b+q")
        press(Qt.Key_Z, Qt.ControlModifier)
        tryCompare(view, "text", "a + b")
        press(Qt.Key_Z, Qt.ControlModifier | Qt.ShiftModifier)
        tryCompare(view, "text", "a + b+q")
        verify(lens.isOpen, "the lens stays open")
        press(Qt.Key_Z, Qt.ControlModifier)
        tryCompare(view, "text", "a + b")
        verify(text().indexOf("+q") < 0)
        win.toggleCursorSide()
        compare(win.cursorSide, "source")
        press(Qt.Key_Z, Qt.ControlModifier)
        verify(text().indexOf("+q") < 0, "undo in the source does not bring the edit back: " + JSON.stringify(text().slice(0, 40)))
    }
    // A click in empty space whose nearest text is an equation: the cursor after it, the lens
    // shut; a click on the equation itself opens it.
    function test_a_click_beside_an_equation_stays_out_of_it() {
        setText("$ sum_(i=1)^n x_i $\n\n#v(4cm)\nEnd.\n", 0)
        place(at("End"))
        toPage()
        const c = caretOf(at("x_i"))
        const width = preview.pageList.itemAtIndex(c.page).widthPt
        clickPagePoint(c.page, width - 15, c.top + c.height / 2)
        settle(300)
        verify(!lens.isOpen, "no lens for a click beside it")
        cursorIs(after("x_i $"), "just after the equation")
        clickPage(at("x_i"))
        tryVerify(() => lens.isOpen, 2000, "a click on it opens it")
    }
    // ML-09: emptied, the field leaves the dollars; Backspace in it then takes the formula away.
    function test_the_dollars_stay() {
        openInline(3)
        keyClick(Qt.Key_A, Qt.ControlModifier)
        keyClick(Qt.Key_Backspace)
        settle()
        verify(text().indexOf("Inline $$ here") >= 0, JSON.stringify(text().slice(0, 40)))
        compare(view.text, "")
        verify(lens.isOpen, "still open, for typing a new formula")
        typeRaw("x")
        verify(text().indexOf("Inline $x$ here") >= 0, JSON.stringify(text().slice(0, 40)))
        keyClick(Qt.Key_Backspace)
        settle()
        verify(text().indexOf("Inline $$ here") >= 0, "a Backspace takes the letter only")
        keyClick(Qt.Key_Backspace)
        settle()
        verify(text().indexOf("Inline  here") >= 0, "a Backspace in the empty field takes the formula: " + JSON.stringify(text().slice(0, 40)))
        verify(!lens.isOpen)
        cursorIs(after("Inline "), "where the formula was")
    }
    // ML-10: the arrows into a formula leave the field shut; Enter (or a click) opens it.
    function test_arrows_do_not_open_the_field() {
        place(after("Inline "))
        press(Qt.Key_Right)
        verify(cursor() > at("$a + b$") && cursor() < after("$a + b$"), "in the formula: " + cursor())
        settle(200)
        verify(!lens.isOpen, "the field stays shut")
        press(Qt.Key_Right)
        cursorIs(after("$a + b$"), "the next Right passes the formula whole")
        press(Qt.Key_Left)
        verify(!lens.isOpen, "back into it from its end, still shut")
        press(Qt.Key_Return)
        tryVerify(() => lens.isOpen, 2000, "Enter opens it")
        tryVerify(() => view.hasFocus, 2000)
        compare(text(), doc, "Enter typed nothing")
        press(Qt.Key_Escape)
        verify(!lens.isOpen)
    }

    // ML-05: leaving by each edge.
    function test_right_past_the_end_data() { return test_left_past_the_start_data() }
    function test_right_past_the_end(data) {
        openInline(6)
        press(Qt.Key_Right, data.modifiers)
        press(Qt.Key_Right, data.modifiers)
        verify(!lens.isOpen, "closed")
        verify(cursor() >= after("$a + b$"), "after the equation: " + cursor())
    }
    function test_left_past_the_start_data() {
        return [{ tag: "Left", modifiers: Qt.NoModifier }, { tag: "Ctrl+Left, by words", modifiers: Qt.ControlModifier }]
    }
    function test_left_past_the_start(data) {
        openInline(1)
        press(Qt.Key_Left, data.modifiers)
        press(Qt.Key_Left, data.modifiers)
        verify(!lens.isOpen, "closed")
        verify(cursor() <= at("$a + b$"), "before the equation: " + cursor())
    }
    function test_escape_goes_after_the_equation() {
        openInline(3)
        press(Qt.Key_Escape)
        verify(!lens.isOpen)
        cursorIs(after("$a + b$"), "Esc")
        compare(win.cursorSide, "page")
    }
    function test_ctrl_enter_goes_to_the_source() {
        openInline(3)
        press(Qt.Key_Return, Qt.ControlModifier)
        verify(!lens.isOpen)
        compare(win.cursorSide, "source")
        cursorIs(at("$a + b$", 3), "the cursor stays in the equation")
    }
    function test_down_and_up_leave_by_lines() {
        openInline(3)
        press(Qt.Key_Down)
        verify(!lens.isOpen, "Down leaves")
        verify(cursor() >= at("Next") && cursor() <= after("Next line of text."), "on the line below: " + cursor())
        openInline(3)
        press(Qt.Key_Up)
        verify(!lens.isOpen, "Up leaves")
        verify(cursor() <= after("= Math"), "on the line above: " + cursor())
    }
    function test_down_out_of_display_math() {
        place(at("sum_", 1))
        tryVerify(() => lens.isOpen, 2000)
        tryVerify(() => view.hasFocus, 2000)
        press(Qt.Key_Down)
        verify(!lens.isOpen)
        verify(cursor() >= at("After"), "below the display equation: " + cursor())
    }

    // ML-06
    function test_shift_carries_the_selection_out() {
        openInline(5)
        press(Qt.Key_Right, Qt.ShiftModifier)
        press(Qt.Key_Right, Qt.ShiftModifier)
        press(Qt.Key_Right, Qt.ShiftModifier)
        verify(editor.hasSelection, "a selection in the editor")
        compare(editor.selectionStart, at("$a + b$", 5))
        verify(editor.selectionEnd >= after("$a + b$"), "out of the equation: " + editor.selectionEnd)
    }

    // ML-07, CU-12
    function test_errors_show_in_the_footer() {
        openInline(6)
        type("/")
        tryVerify(() => view.error !== "", 3000, "the error shows: " + JSON.stringify(Workspace.diagnostics))
        verify(lens.fadedAreas.length > 0, "the equation fades on the page")
        verify(lens.stale, "the pages are stale")
        type("2")
        tryVerify(() => view.error === "", 3000, "the error goes")
        compare(lens.fadedAreas.length, 0)
    }

    // ML-08
    function test_remote_edit_shows_in_the_lens() {
        openInline(3)
        const at1 = at("b$")
        editor.replaceRange(at1, at1 + 1, "beta")
        settle()
        tryCompare(view, "text", "a + beta")
        verify(lens.isOpen)
    }

    // The display equation's label in the lens (WG-06 for equations).
    function test_display_lens_knows_the_label() {
        place(at("sum_", 1))
        tryVerify(() => lens.isOpen, 2000)
        verify(lens.labelled !== null, "the equation's label is found")
        compare(lens.labelled.label.name, "eq")
    }

    // CU-11: carets inside the equation at glyph edges, moving with the cursor.
    function test_carets_inside_math() {
        toSource()
        const start = at("sum_")
        let last = null
        for (let p = start; p < at(" $ <eq>"); ++p) {
            place(p)
            const c = myCaret()
            verify(c !== null, "a caret at " + p)
            if (last)
                verify(c.page === last.page, "same page")
            last = c
        }
        const big = caretOf(at("sum") + 1)
        const small = caretOf(at("x_i") + 1)
        verify(big.height >= small.height, "a big operator's caret is at least as tall")
    }

    // ML-11: a click on a display equation's own area, just past its last glyph (where the place
    // found is after its closing "$"), opens its field, as a click on inline math does; beside
    // it (the test above) it does not.
    function test_a_click_at_a_display_equations_edge_opens_it() {
        const eq = { start: at("$ sum_"), end: after("(y + 2) $") }
        const areas = Workspace.carets.areasOf(editor.path, eq.start, eq.end)
        verify(areas.length > 0, "the equation shows")
        const right = Math.max(...areas.map(a => a.x + a.width))
        const a = areas.find(r => r.x + r.width === right)
        clickPagePoint(a.page, right + 1, a.y + a.height / 2)
        tryVerify(() => lens.isOpen, 2000, "its field opens: cursor at " + cursor() + " of " + eq.start + "-" + eq.end)
        verify(cursor() > eq.start && cursor() < eq.end, "inside it")
    }
    // ML-12: Enter at a display equation's end makes the new paragraph after its label.
    function test_enter_at_a_display_equations_end_keeps_its_label() {
        place(after("(y + 2) $"))
        verify(!lens.isOpen)
        press(Qt.Key_Return)
        verify(text().indexOf("(y + 2) $ <eq>") >= 0, "the formula and its label together: " + JSON.stringify(text()))
        verify(cursor() > after("<eq>"), "after the label: " + cursor())
    }
    // ML-13: a formula fixed in the dock leaves the pages where they were: the view given back
    // after the error does not jump to put the cursor a third of the way down.
    function test_the_pages_stay_after_an_error_fixed_in_the_dock() {
        let t = "= Long\n\n"
        for (let i = 0; i < 40; ++i)
            t += "Line " + i + " of text that goes on.\n\n"
        setText(t + "Since $Q_k$ is regular.\n\n" + t, 0)
        const l = preview.pageList
        place(at("Q_k", 1))
        toPage()
        const c = myCaret()
        const item = l.itemAtIndex(c.page)
        l.contentY = item.y + c.top * item.pageScale - l.height * 0.7 // the formula low in the view
        settle(300)
        tryVerify(() => lens.isOpen, 2000)
        const before = l.contentY
        typeRaw("j")
        tryVerify(() => Workspace.errorCount > 0, 3000, "an unknown variable")
        keyClick(Qt.Key_Backspace)
        tryVerify(() => Workspace.errorCount === 0, 3000)
        keyClick(Qt.Key_Escape)
        settle(500)
        verify(Math.abs(l.contentY - before) < 20, "the pages moved by " + (l.contentY - before))
    }
}
