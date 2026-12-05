import QtQuick
import QtTest
import Typstuff

// ED-32: Ctrl+/ comments the cursor's line, or the selected lines, out and back in, one step to
// undo each (the toggling itself as text: tests/qml/tst_comments.qml).
AppCase {
    name: "CommentLines"

    readonly property string doc: "= Lines\n\nFirst para.\n\nSecond para.\n\n- one\n- two\n"

    function initTestCase() { openProject({ "main.typ": doc }) }
    function init() {
        setText(doc, 0)
        toSource()
    }

    function test_ctrl_slash_comments_lines() {
        place(at("Second para", 3))
        press(Qt.Key_Slash, Qt.ControlModifier)
        verify(text().indexOf("\n// Second para.\n") >= 0, JSON.stringify(text()))
        cursorIs(at("Second para", 3), "the cursor stays on its text")
        editor.select(at("- one"), after("- two"))
        press(Qt.Key_Slash, Qt.ControlModifier)
        verify(text().indexOf("\n// - one\n// - two\n") >= 0, JSON.stringify(text()))
        press(Qt.Key_Slash, Qt.ControlModifier)
        verify(text().indexOf("\n- one\n- two\n") >= 0, "back in: " + JSON.stringify(text()))
        for (let i = 0; i < 3; ++i) press(Qt.Key_Z, Qt.ControlModifier)
        compare(text(), doc, "one step each")
    }
    function test_not_on_the_pages() {
        toPage()
        place(at("First para", 2))
        press(Qt.Key_Slash, Qt.ControlModifier)
        verify(text().indexOf("// First") < 0, JSON.stringify(text()))
    }
}
