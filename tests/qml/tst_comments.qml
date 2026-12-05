import QtQuick
import QtTest
import "../../src/ui/qml/Comments.js" as Comments

// Ctrl+/ as text: lines commented out at their least indentation, or back in when all are;
// blank lines left alone.
TestCase {
    name: "Comments"

    function toggled(text, from, to) {
        const edit = Comments.toggle(text, from, to)
        return edit ? text.slice(0, edit.from) + edit.text + text.slice(edit.to) : null
    }

    function test_the_cursors_line_commented_and_back() {
        const doc = "a\n  b c\nd\n"
        compare(toggled(doc, 4, 4), "a\n  // b c\nd\n")
        compare(Comments.toggle(doc, 4, 4).shift, 3, "the cursor stays on its text")
        compare(toggled("a\n  // b c\nd\n", 7, 7), doc)
        compare(toggled("//x\n", 0, 0), "x\n", "without a space after the marks too")
    }
    function test_selected_lines_keep_their_shape() {
        const doc = "  a\n\n    b\nc\n"
        compare(toggled(doc, 0, doc.indexOf("b")), "  // a\n\n  //   b\nc\n", "blank lines left alone")
        compare(toggled(doc, 0, doc.indexOf("c")), "  // a\n\n  //   b\nc\n", "a line the selection only reaches the start of is left out")
    }
    function test_mixed_lines_are_all_commented() {
        compare(toggled("// a\nb\n", 0, 6), "// // a\n// b\n")
        compare(toggled("// // a\n// b\n", 0, 10), "// a\nb\n")
    }
    function test_another_languages_marker() {
        compare(Comments.toggle("a\n  b", 0, 4, "%").text, "% a\n%   b")
        compare(Comments.toggle("% a\n%b", 0, 5, "%").text, "a\nb", "uncommented, with or without a space")
        compare(Comments.toggle("// a", 0, 0, "%").text, "% // a", "another language's marks are text")
    }
    function test_blank_lines_alone_are_not_changed() {
        compare(Comments.toggle("a\n\n  \nb", 2, 5), null)
    }
}
