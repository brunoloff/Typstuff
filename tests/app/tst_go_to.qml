import QtQuick
import QtTest
import PeerType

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
        toSource()
    }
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
}
