import QtQuick
import QtTest
import PeerType

// ED-18, ED-19: Ctrl+Tab between the files last open in the editor, and each file's cursor kept.
// Ctrl is held with keyPress alone: keyClick with a modifier lets go of it too.
AppCase {
    name: "FileSwitcher"

    function lines(name) {
        let t = ""
        for (let i = 1; i <= 80; ++i)
            t += name + " line " + i + "\n\n"
        return t
    }
    function initTestCase() {
        openProject({ "main.typ": "#include \"b.typ\"\n#include \"c.typ\"\n" + lines("Main"),
                      "b.typ": lines("Bee"), "c.typ": lines("Sea"), "d.typ": lines("Dee") }, "main.typ")
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        toSource()
    }
    function switcher() { return findChild(win, "fileSwitcher") }
    // main, then b, then c: c is current, b the previous file, main the one before.
    function visitAll() {
        openFile("main.typ")
        openFile("b.typ")
        openFile("c.typ")
    }

    function test_the_list_is_the_files_last_open_current_first() {
        visitAll()
        compare(switcher().files.slice(0, 3), ["c.typ", "b.typ", "main.typ"])
    }
    function test_ctrl_tab_chooses_and_letting_go_of_ctrl_opens() {
        visitAll()
        keyPress(Qt.Key_Control)
        keyPress(Qt.Key_Tab, Qt.ControlModifier)
        tryVerify(() => switcher().opened, 2000, "Ctrl+Tab opens the switcher")
        compare(switcher().chosen, 1, "the previous file chosen")
        keyPress(Qt.Key_Tab, Qt.ControlModifier)
        compare(switcher().files[switcher().chosen], "main.typ", "Ctrl+Tab goes down")
        keyPress(Qt.Key_Backtab, Qt.ControlModifier | Qt.ShiftModifier)
        compare(switcher().files[switcher().chosen], "b.typ", "Ctrl+Shift+Tab goes up")
        verify(switcher().opened, "it stays open while Ctrl is held")
        keyRelease(Qt.Key_Control)
        tryVerify(() => !switcher().opened, 2000)
        tryCompare(editor, "path", "b.typ", 3000, "letting go of Ctrl opens the chosen file")
        compare(switcher().files.slice(0, 2), ["b.typ", "c.typ"], "and it is now the latest")
    }
    function test_ctrl_tab_twice_quickly_goes_back_and_forth() {
        visitAll()
        keyPress(Qt.Key_Control)
        keyPress(Qt.Key_Tab, Qt.ControlModifier)
        keyRelease(Qt.Key_Control)
        tryCompare(editor, "path", "b.typ", 3000)
        keyPress(Qt.Key_Control)
        keyPress(Qt.Key_Tab, Qt.ControlModifier)
        keyRelease(Qt.Key_Control)
        tryCompare(editor, "path", "c.typ", 3000, "back to the file before")
    }
    function test_escape_keeps_the_current_file() {
        visitAll()
        keyPress(Qt.Key_Control)
        keyPress(Qt.Key_Tab, Qt.ControlModifier)
        tryVerify(() => switcher().opened, 2000)
        keyPress(Qt.Key_Escape, Qt.ControlModifier)
        tryVerify(() => !switcher().opened, 2000)
        keyRelease(Qt.Key_Control)
        compare(editor.path, "c.typ")
    }
    function test_each_file_keeps_its_cursor_and_scroll() {
        openFile("c.typ")
        const where = at("Sea line 60")
        place(where)
        // Lines around the cursor, as coming back keeps them (tst_switching): a scroll with its
        // line flush with an edge is not kept as it is.
        editor.ensureCursorVisible(5)
        settle()
        const scrolled = editor.flick.contentY
        verify(scrolled > 100, "scrolled down: " + scrolled)
        openFile("b.typ")
        place(at("Bee line 3"))
        openFile("c.typ")
        tryCompare(editor, "cursorPosition", where, 3000, "the cursor where it was")
        tryVerify(() => Math.abs(editor.flick.contentY - scrolled) < 2, 3000,
                  "scrolled as it was: " + editor.flick.contentY + " vs " + scrolled)
        openFile("b.typ")
        tryCompare(editor, "cursorPosition", at("Bee line 3"), 3000)
    }
    // A file opened for the first time shows its top, the cursor there (not at its end, where
    // loading its text leaves it); one visited before keeps its place.
    function test_a_file_seen_first_opens_at_its_top() {
        openFile("main.typ")
        place(at("Main line 70"))
        editor.ensureCursorVisible()
        settle(300)
        openFile("d.typ")
        settle(300)
        compare(cursor(), 0)
        compare(editor.flick.contentY, 0)
        place(at("Dee line 50"))
        openFile("main.typ")
        tryCompare(editor, "cursorPosition", at("Main line 70"), 3000, "a visited file keeps its place")
    }
    // It opens under the cursor, or above it when there is no room below.
    function openAt(position) {
        openFile("c.typ")
        place(position)
        editor.ensureCursorVisible()
        settle()
        keyPress(Qt.Key_Control)
        keyPress(Qt.Key_Tab, Qt.ControlModifier)
        tryVerify(() => switcher().opened, 2000)
        const rect = editor.cursorRectIn(switcher().parent)
        const box = { y: switcher().y, height: switcher().height }
        keyPress(Qt.Key_Escape, Qt.ControlModifier)
        keyRelease(Qt.Key_Control)
        tryVerify(() => !switcher().opened, 2000)
        return { rect: rect, box: box }
    }
    function test_it_opens_under_the_cursor() {
        visitAll()
        const near = openAt(at("Sea line 2"))
        verify(near.box.y >= near.rect.y + near.rect.height, "below: " + JSON.stringify(near))
        verify(near.box.y - (near.rect.y + near.rect.height) < 20, "right below: " + JSON.stringify(near))
    }
    function test_near_the_bottom_it_opens_above_the_cursor() {
        visitAll()
        openFile("c.typ")
        place(at("Sea line 2"))
        // The cursor on the window's last lines: scrolled so that its line is at the bottom.
        const line = at("Sea line 70")
        editor.setCursor(line)
        const r = editor.textArea.cursorRectangle
        editor.flick.contentY = Math.max(0, r.y - editor.flick.height + 2 * r.height)
        settle()
        const low = openAt(line)
        verify(low.box.y + low.box.height <= low.rect.y, "above: " + JSON.stringify(low))
    }
}
