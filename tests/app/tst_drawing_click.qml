import QtQuick
import QtTest
import Typstuff

// PG-20: a click on text that a function from another file draws (as a cetz drawing's labels,
// made in figures.typ) leaves the cursor in the file being edited, at the call that draws it;
// the dock offers the definition. Text of an included file still goes to that file, and
// Ctrl+click still goes where Typst says.
AppCase {
    name: "DrawingClick"

    readonly property string mainText: "#import \"figures.typ\": squares\n= Drawings\n\nAbove the drawing.\n\n"
        + "#squares(3)\n\nBelow the drawing.\n\n#include \"part.typ\"\n"
    readonly property string figuresText: "#let squares(n) = {\n  for i in range(n) [Square row #i \\ ]\n}\n"

    function initTestCase() {
        openProject({ "main.typ": mainText, "figures.typ": figuresText, "part.typ": "Text of the part.\n" }, "main.typ")
        verify(Workspace.errorCount === 0, JSON.stringify(Workspace.diagnostics))
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        if (editor.path !== "main.typ")
            openFile("main.typ")
        place(at("Above"))
        toPage()
    }
    // A click on text of another file, where it shows.
    function clickIn(path, needle, modifiers) {
        const position = figuresText.indexOf(needle) >= 0 && path === "figures.typ" ? figuresText.indexOf(needle) : 0
        const c = Workspace.carets.caretAt(path, position + 2)
        wait(600) // not a double click with the click before
        verify(c.page !== undefined, needle + " shows on the pages")
        clickPagePoint(c.page, c.x, c.top + c.height / 2, modifiers)
    }
    function offer() { return findChild(preview.pageDock, "drawingDefinition") }

    function test_a_click_on_a_drawing_stays_at_its_call() {
        clickIn("figures.typ", "Square row")
        settle(200)
        compare(editor.path, "main.typ", "still the file being edited")
        cursorIs(at("#squares(3)") + 1, "in the call")
        tryVerify(() => offer().visible, 2000, "the dock offers the definition")
        compare(offer().text, "Go to the definition in figures.typ")
        mouseClick(offer())
        tryCompare(editor, "path", "figures.typ", 3000)
        tryVerify(() => cursor() === at("let squares"), 2000, "at the definition: " + cursor())
    }
    // Moving on from the call, the offer goes.
    function test_the_offer_goes_with_the_cursor() {
        clickIn("figures.typ", "Square row")
        tryVerify(() => offer().visible, 2000)
        place(at("Below"))
        tryVerify(() => !offer().visible, 2000)
    }
    function test_an_included_file_and_ctrl_click_go_there() {
        clickIn("part.typ", "Text of the part")
        tryCompare(editor, "path", "part.typ", 3000)
        openFile("main.typ")
        toPage()
        clickIn("figures.typ", "Square row", Qt.ControlModifier)
        tryCompare(editor, "path", "figures.typ", 3000)
    }
}
