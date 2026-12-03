import QtQuick
import QtTest
import Typstuff

// PG-02: Left and Right on the pages by footnotes: into an empty note (at the foot of the page,
// where its card lets it be written), and out of a note back to its marker in the line, even
// when the footnote ends its paragraph.
AppCase {
    name: "PageFootnotes"

    readonly property string mainText: "= Notes\n\nBefore#footnote[] after the empty one.\n\n"
        + "End of a paragraph.#footnote[Last note]\n\nNext paragraph.\n"

    function initTestCase() { openProject({ "main.typ": mainText }, "main.typ") }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        setText(mainText, 0)
        toPage()
    }
    function lineOf(position) { return caretOf(position).top }

    function test_right_enters_an_empty_footnote_and_comes_back() {
        place(at("#footnote[]"))
        const line = lineOf(cursor())
        press(Qt.Key_Right)
        compare(cursor(), after("#footnote["), "inside the empty note")
        verify(myCaret().top > line + 300, "at the foot of the page: " + JSON.stringify(myCaret()))
        tryVerify(() => preview.pageCards.isOpen, 3000, "its card opens")
        press(Qt.Key_Right)
        compare(cursor(), after("#footnote[]"), "after the footnote")
        verify(Math.abs(myCaret().top - line) < 6, "back on the line")
        press(Qt.Key_Left)
        compare(cursor(), after("#footnote["), "Left goes back into the note")
    }
    function test_typing_in_an_empty_footnote_writes_the_note() {
        place(at("#footnote[]"))
        press(Qt.Key_Right)
        type("Written")
        verify(text().indexOf("#footnote[Written]") >= 0, JSON.stringify(text().slice(0, 60)))
    }
    function test_right_out_of_a_note_ending_a_paragraph_stops_after_its_marker() {
        place(after("Last not"))
        press(Qt.Key_Right)
        press(Qt.Key_Right)
        compare(cursor(), after("[Last note]"), "right after the footnote")
        const line = lineOf(after("End of a paragraph."))
        verify(Math.abs(myCaret().top - line) < 6, "on its paragraph's line: " + JSON.stringify(myCaret()))
        press(Qt.Key_Right)
        verify(cursor() >= at("Next paragraph"), "then the next paragraph")
    }
}
