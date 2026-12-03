import QtQuick
import QtTest
import Typstuff

// NV-01…NV-03: going to definitions (F12, Ctrl+click), back and forward through the places
// the editor has been (Alt+Left / Alt+Right, the top bar's arrows, the popup while Alt is held),
// and a label's references (the strip, F8).
AppCase {
    name: "GoTo"

    readonly property string mainText: "#set heading(numbering: \"1.\")\n#import \"lib.typ\": shout\n"
        + "#let greet(x) = [Hi #x]\n= Intro <intro>\n#greet[you] #shout[a]\n"
        + "See @intro and @intro again.\n#include \"lib.typ\"\n"
    readonly property string libText: "#let shout(x) = upper(x)\n\nSee @intro from lib.\n"

    function initTestCase() {
        openProject({ "main.typ": mainText, "lib.typ": libText }, "main.typ")
        tryVerify(() => Workspace.errorCount === 0, 5000, JSON.stringify(Workspace.diagnostics))
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        if (editor.path !== "main.typ")
            openFile("main.typ")
        if (text() !== mainText)
            setText(mainText, 0)
        toSource()
    }
    // Pages of a few lines each, enough for the source to scroll.
    function longText() {
        let t = "= Long\n"
        for (let page = 1; page <= 4; ++page) {
            t += "Page" + page + " starts here.\n\n"
            for (let line = 0; line < 30; ++line)
                t += "Filler line " + line + " of page " + page + ".\n\n"
            t += page < 4 ? "#pagebreak()\n" : ""
        }
        return t
    }
    function cursorShownInSource() {
        const r = area.positionToRectangle(cursor())
        return r.y >= editor.flick.contentY && r.y + r.height <= editor.flick.contentY + editor.flick.height
    }
    function lineBox() { return findChild(win, "goToLine") }
    function history() { return findChild(win, "placeHistory") }
    function goFrom(position) {
        place(position)
        keyClick(Qt.Key_F12)
    }

    function test_f12_goes_to_a_definition_and_alt_left_comes_back() {
        const usage = at("#greet[you]") + 2
        goFrom(usage)
        tryCompare(editor, "cursorPosition", at("greet(x)"), 3000, "to the #let")
        tryVerify(() => findChild(editor, "toast").shown, 2000, "it says where it came from")
        verify(history().canBack)
        keyClick(Qt.Key_Left, Qt.AltModifier)
        tryCompare(editor, "cursorPosition", usage, 3000, "Alt+Left goes back")
        keyClick(Qt.Key_Right, Qt.AltModifier)
        tryCompare(editor, "cursorPosition", at("greet(x)"), 3000, "Alt+Right goes forward")
    }
    function test_f12_goes_into_other_files_and_to_labels() {
        goFrom(at("#shout[a]") + 2)
        tryCompare(editor, "path", "lib.typ", 3000, "an imported name: its file")
        tryCompare(editor, "cursorPosition", at("shout(x)"), 3000)
        openFile("main.typ")
        goFrom(at("@intro") + 2)
        tryVerify(() => cursor() >= at("= Intro") && cursor() <= at("<intro>"), 3000,
                  "a reference: the labelled heading, at " + cursor())
        openFile("main.typ")
        goFrom(text().lastIndexOf("lib.typ") + 1)
        tryCompare(editor, "path", "lib.typ", 3000, "an include's path: the file")
    }
    function test_ctrl_click_on_an_underlined_name_goes_there() {
        const r = editor.textArea.positionToRectangle(at("#greet[you]") + 3)
        mouseMove(editor.textArea, r.x + 1, r.y + r.height / 2)
        keyPress(Qt.Key_Control)
        tryVerify(() => editor.navigation.link !== null, 3000, "underlined with Ctrl held")
        mouseClick(editor.textArea, r.x + 1, r.y + r.height / 2, Qt.LeftButton, Qt.ControlModifier)
        keyRelease(Qt.Key_Control)
        tryCompare(editor, "cursorPosition", at("greet(x)"), 3000)
        compare(win.cursorSide, "source", "it stays in the source")
        mouseMove(editor.textArea, r.x + 1, r.y + r.height / 2)
        tryVerify(() => editor.navigation.link === null, 2000, "no underline without Ctrl")
    }
    function test_the_strip_lists_a_label_s_references_and_f8_steps_through_them() {
        place(at("<intro>") + 2)
        const strip = editor.navigation.references
        tryVerify(() => strip.opened, 3000, "on the label")
        compare(strip.places.length, 4, JSON.stringify(strip.places))
        verify(strip.places[0].definition, "the label first")
        compare(strip.places.filter(p => p.path === "lib.typ").length, 1, "references in other files too")
        keyClick(Qt.Key_F8)
        tryCompare(editor, "cursorPosition", at("@intro"), 3000, "F8: the first reference")
        tryVerify(() => strip.opened && strip.current === 1, 3000, "the strip follows")
        keyClick(Qt.Key_F8)
        tryCompare(editor, "cursorPosition", text().lastIndexOf("@intro"), 3000, "the next")
        keyClick(Qt.Key_F8)
        tryCompare(editor, "path", "lib.typ", 3000, "into the other file")
        keyClick(Qt.Key_F8, Qt.ShiftModifier)
        tryCompare(editor, "path", "main.typ", 3000, "Shift+F8 goes back")
    }
    function test_holding_alt_shows_the_places() {
        history().clear()
        goFrom(at("#greet[you]") + 2)
        tryCompare(editor, "cursorPosition", at("greet(x)"), 3000)
        goFrom(at("#shout[a]") + 2)
        tryCompare(editor, "path", "lib.typ", 3000)
        compare(history().places.length, 4, JSON.stringify(history().places))
        const popup = findChild(win, "historyPopup")
        keyPress(Qt.Key_Alt)
        keyPress(Qt.Key_Left, Qt.AltModifier)
        tryVerify(() => popup.opened, 2000, "Alt+Left held: the places")
        keyPress(Qt.Key_Left, Qt.AltModifier)
        keyPress(Qt.Key_Left, Qt.AltModifier)
        compare(popup.chosen, 0, "three steps back: the first place")
        keyRelease(Qt.Key_Alt)
        tryVerify(() => !popup.opened, 2000)
        tryCompare(editor, "path", "main.typ", 3000)
        verify(history().canForward)
        mouseClick(findChild(win, "backButton"))
        compare(history().index, 0, "nothing further back")
    }
    // NV-16: Ctrl+G in the source: a box for the line's number; Enter goes to its start (the
    // last line for a number past the end), in view; Esc goes nowhere; the digits never reach the
    // text.
    function test_ctrl_g_goes_to_a_line() {
        setText(longText(), 0)
        toSource()
        keyClick(Qt.Key_G, Qt.ControlModifier)
        tryVerify(() => lineBox().opened && lineBox().field.activeFocus, 2000, "the box has the keyboard")
        const line = text().split("\n").findIndex(l => l.startsWith("Page3")) + 1
        typeRaw(String(line))
        keyClick(Qt.Key_Return)
        compare(cursor(), at("Page3"), "the start of line " + line)
        verify(!lineBox().opened && area.activeFocus, "closed, the keyboard back in the text")
        tryVerify(cursorShownInSource, 2000, "the line in view")
        compare(text(), longText(), "the digits did not go into the text")
        keyClick(Qt.Key_G, Qt.ControlModifier)
        typeRaw("7")
        keyClick(Qt.Key_Escape)
        compare(cursor(), at("Page3"), "Esc: the cursor stays")
        verify(!lineBox().opened && area.activeFocus)
        keyClick(Qt.Key_G, Qt.ControlModifier)
        typeRaw("99999")
        keyClick(Qt.Key_Return)
        compare(cursor(), text().lastIndexOf("\n") + 1, "past the end: the last line")
        compare(text(), longText())
    }
    // NV-16: Ctrl+G on the pages, continuous: the page at the top of the view and the cursor on
    // its first text, the source scrolled there.
    function test_ctrl_g_on_the_pages_moves_the_cursor() {
        setText(longText(), 0)
        tryVerify(() => preview.pageList.count >= 4, 10000)
        editor.flick.contentY = 0
        toPage()
        keyClick(Qt.Key_G, Qt.ControlModifier)
        tryVerify(() => findChild(win, "pageField").activeFocus, 2000, "the page field")
        keyClick(Qt.Key_3)
        keyClick(Qt.Key_Return)
        settle()
        verify(cursor() >= at("Page3") && cursor() <= after("Page3 starts"), "on page 3's first text: " + cursor())
        compare(win.cursorSide, "page")
        tryVerify(cursorShownInSource, 2000, "the source follows: " + editor.flick.contentY)
        compare(text(), longText(), "the digits did not go into the text")
    }
}
