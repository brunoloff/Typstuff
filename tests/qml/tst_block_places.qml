import QtQuick
import QtTest
import "../../src/ui/qml/BlockPlaces.js" as BlockPlaces

// Where an insert that is a block (theorem, proof, numbered equation, table, figure) goes: at
// the cursor on an empty line, in place of a selection, else after the cursor's paragraph or
// heading, never inside it.
TestCase {
    name: "BlockPlaces"

    readonly property string doc: "= Intro\nFirst line\nsecond line.\n\nNext.\n\n#theorem[One\nTwo]\n"

    function test_after_the_heading_line() {
        const end = doc.indexOf("\n")
        compare(BlockPlaces.place(doc, 3, 3), end, "mid-heading: after its line, not into its title")
        compare(BlockPlaces.place(doc, 0, 0), end, "at its start too")
    }
    function test_after_the_paragraph() {
        const end = doc.indexOf("second line.") + "second line.".length
        compare(BlockPlaces.place(doc, doc.indexOf("line"), doc.indexOf("line")), end, "from its first line")
        compare(BlockPlaces.place(doc, end, end), end, "at its end, where it is")
    }
    function test_at_the_cursor_on_an_empty_line_or_a_selection() {
        const blank = doc.indexOf("\n\n") + 1
        compare(BlockPlaces.place(doc, blank, blank), blank)
        compare(BlockPlaces.place(doc, 10, 14), 10, "the selection becomes its content")
        const open = doc.indexOf("#theorem") + 3
        compare(BlockPlaces.place(doc, open, open), open, "a line opening a block over lines has no paragraph")
    }
    function test_a_paragraph_stops_before_a_heading_or_a_block() {
        const t = "Text.\n= Next\n"
        compare(BlockPlaces.place(t, 1, 1), 5, "the heading below is not the paragraph's")
        const s = "#slide[\n- a\n- b\n]\n"
        compare(BlockPlaces.place(s, s.indexOf("- a"), s.indexOf("- a")), s.indexOf("\n]"), "the slide's ] is not")
    }
}
