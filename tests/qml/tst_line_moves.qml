import QtQuick
import QtTest
import "../../src/ui/qml/LineMoves.js" as LineMoves

// Alt+Up and Alt+Down as text: lines move past their neighbours; across a blank line a block
// trades places with the whole paragraph there, the blank line staying between (paragraphs never
// merge); on the pages the block is the cursor's paragraph or list item.
TestCase {
    name: "LineMoves"

    readonly property string doc: "A one.\nA two.\n\nB one.\n\n- x\n- y\n"

    // The text after the move, and how far the selection went.
    function moved(text, from, to, direction, paragraph) {
        const edit = LineMoves.move(text, from, to, direction, paragraph)
        if (!edit)
            return null
        return { text: text.slice(0, edit.from) + edit.text + text.slice(edit.to), shift: edit.shift }
    }

    function test_a_line_moves_within_its_paragraph() {
        const r = moved(doc, 1, 1, 1, false) // in "A one."
        compare(r.text, "A two.\nA one.\n\nB one.\n\n- x\n- y\n")
        compare(r.shift, "A two.\n".length)
    }
    function test_a_whole_paragraph_passes_the_next_one() {
        const at = doc.indexOf("B one.")
        compare(moved(doc, at, at, -1, false).text, "B one.\n\nA one.\nA two.\n\n- x\n- y\n",
                "past the paragraph above, the blank line between")
    }
    function test_part_of_a_paragraph_moves_a_line_at_a_time() {
        const at = doc.indexOf("A two.")
        compare(moved(doc, at, at, 1, false).text, "A one.\n\nA two.\nB one.\n\n- x\n- y\n")
    }
    function test_on_the_pages_the_whole_paragraph_moves() {
        const r = moved(doc, 2, 2, 1, true)
        compare(r.text, "B one.\n\nA one.\nA two.\n\n- x\n- y\n")
        compare(r.shift, "B one.\n\n".length)
        const back = moved(r.text, r.text.indexOf("A one."), r.text.indexOf("A one."), -1, true)
        compare(back.text, doc, "and back up")
    }
    function test_a_list_item_moves_alone() {
        const at = doc.indexOf("- y")
        compare(moved(doc, at, at, -1, true).text, "A one.\nA two.\n\nB one.\n\n- y\n- x\n")
    }
    function test_selected_lines_move_together() {
        const r = moved(doc, 0, doc.indexOf("\n\n") + 1, 1, false) // both A lines, to the newline
        compare(r.text, "B one.\n\nA one.\nA two.\n\n- x\n- y\n", "a whole paragraph selected")
    }
    function test_at_the_ends_nothing_moves() {
        compare(LineMoves.move(doc, 0, 0, -1, false), null, "the first line")
        compare(LineMoves.move("one\ntwo", 5, 5, 1, true), null, "the last line")
    }
    function test_blank_lines_only_swap_with_a_line() {
        compare(moved("a\n\nb", 2, 2, 1, false).text, "a\nb\n", "a blank line passes one line")
    }
}
