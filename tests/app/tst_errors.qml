import QtQuick
import QtTest
import PeerType

// CP-14, CP-15: compile errors where they are. In the source: a mark behind the line number, a
// wavy line under the error, a card while the cursor is on it or the mouse over its line. On the
// pages (from before the error): what was typed since drawn where it goes, and the card.
AppCase {
    name: "Errors"

    readonly property string doc: "= Notes\n\nFirst paragraph here.\n\nSecond paragraph here.\n"

    function initTestCase() { openProject({ "main.typ": doc }, "main.typ") }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        setText(doc, 0)
        tryCompare(Workspace, "errorCount", 0, 5000)
    }
    function sourceCard() { return findChild(editor, "errorCard") }

    function test_the_source_marks_an_error_and_its_card_says_what_it_is() {
        toSource()
        place(after("First paragraph"))
        type(" <oops")
        tryVerify(() => Workspace.errorCount > 0, 5000, "an unclosed label fails the compile")
        tryVerify(() => sourceCard().visible, 3000, "the cursor is on it: the card")
        verify(editor.errorMarks.errorLines.indexOf(3) >= 0, "a mark on line 3: " + JSON.stringify(editor.errorMarks.errorLines))
        verify(findChild(editor, "wave") !== null, "a wavy line under it")
        verify(editor.errorMarks.shown[0].message.indexOf("unclosed label") >= 0, editor.errorMarks.shown[0].message)
        place(at("Second"))
        tryVerify(() => !sourceCard().visible, 2000, "elsewhere: no card")
        const r = editor.textArea.positionToRectangle(at("First"))
        mouseMove(editor.textArea, r.x + 2, r.y + r.height / 2)
        tryVerify(() => sourceCard().visible, 2000, "the mouse over its line: the card")
        mouseMove(editor.textArea, 2, editor.textArea.height - 4)
        tryVerify(() => !sourceCard().visible, 2000)
    }
    function test_on_the_pages_an_error_shows_as_code_and_the_rest_as_it_is() {
        toPage()
        place(after("First paragraph"))
        type(" <oops more")
        tryVerify(() => Workspace.errorCount > 0, 5000)
        tryVerify(() => Workspace.errorsShownAsCode, 5000, "the pages show the text now, its error as code")
        verify(!(Workspace.carets.typedAhead.text), "nothing the pages lack: " + JSON.stringify(Workspace.carets.typedAhead))
        // My caret is after what was typed, on the page, exactly.
        caretSettled()
        const c = myCaret()
        verify(c && c.exact, "my caret: " + JSON.stringify(c))
        const word = Workspace.carets.caretAt(editor.path, after(" <oops more") - 1)
        verify(Math.abs(c.top - word.top) < 1 && c.x > word.x, "after the typed text, on its line")
        // A click on the code is a place in the real text.
        const inCode = Workspace.carets.caretAt(editor.path, at("<oops") + 2)
        const found = Workspace.carets.positionAt(inCode.page, inCode.x + 0.5, inCode.top + inCode.height / 2)
        verify(Math.abs(found.position - (at("<oops") + 2)) <= 1, "in the code: " + JSON.stringify(found) + " vs " + (at("<oops") + 2))
        // The card while the cursor is in the error.
        place(at("<oops") + 2)
        const errors = findChild(preview, "typedAhead").parent
        tryVerify(() => errors.cardPopup.visible, 3000, "its card")
        editor.replaceRange(at(" <oops"), after(" <oops"), "")
        tryCompare(Workspace, "errorCount", 0, 5000)
        tryVerify(() => !Workspace.errorsShownAsCode && !errors.cardPopup.visible, 3000, "fixed: the pages as they are")
    }
    function test_the_status_says_the_pages_are_from_before_the_error() {
        toSource()
        place(after("First paragraph"))
        type(" <oops")
        tryVerify(() => Workspace.errorCount > 0, 5000)
        tryVerify(() => findChild(win, "compileTime").text.indexOf("as code") >= 0, 3000, findChild(win, "compileTime").text)
    }
    // One thing at a time: while completions are open nothing else shows; the card of an error
    // being typed waits for a pause.
    function test_completions_first_and_no_nagging_while_typing() {
        toSource()
        place(after("First paragraph"))
        type(" #out")
        tryVerify(() => editor.completionPopup.visible, 5000, "completions for #out")
        tryVerify(() => Workspace.errorCount > 0, 5000, "a name half typed is an error")
        compare(editor.errorMarks.shown.length, 0, "no error card over the completions")
        verify(!editor.paramCard.opened, "no parameter card either")
        keyClick(Qt.Key_Escape)
        tryVerify(() => !editor.completionPopup.visible, 2000)
        tryVerify(() => sourceCard().visible, 4000, "after a pause, the error's card")
        editor.replaceRange(at(" #out"), after(" #out"), "")
        tryCompare(Workspace, "errorCount", 0, 5000)
    }
}
