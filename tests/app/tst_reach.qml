import QtQuick
import QtTest
import Typstuff

// Where things are and how to get there: the first error in the status bar and F8 through the
// errors, a stray $ marked where it is, the section in the top bar, the pages following a file
// change, F6 round the window's areas, Alt and a letter for the menus, and one side panel width.
AppCase {
    name: "Reach"

    readonly property string mainText: "= Intro\n\nFirst paragraph here.\n\n= Methods\n\nSecond paragraph here.\n\n#include \"part.typ\"\n"
    readonly property string partText: "= Part heading\n\n" + "Filler line in the part.\n\n".repeat(60) + "End of the part.\n"

    function initTestCase() { openProject({ "main.typ": mainText, "part.typ": partText }, "main.typ") }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        if (editor.path !== "main.typ")
            openFile("main.typ")
        setText(mainText, 0)
        tryCompare(Workspace, "errorCount", 0, 5000)
        toSource()
    }

    // CP-18: the first error's message in the status bar, a click going to it; F8 and Shift+F8
    // through the errors, round the ends.
    function test_the_status_bar_names_the_first_error_and_f8_goes_through_them() {
        const first = findChild(editor, "firstError")
        verify(!first.visible, "no error: no message")
        setText(mainText.replace("First paragraph", "First <nada paragraph").replace("Second paragraph", "Second <nope paragraph"), 0)
        tryVerify(() => Workspace.errorCount >= 1 && first.visible, 5000)
        verify(first.text.indexOf("main.typ:3") >= 0, first.text)
        mouseClick(first)
        tryCompare(editor, "cursorPosition", at("<nada"), 3000, "the click goes to it")
        place(0)
        keyClick(Qt.Key_F8)
        tryCompare(editor, "cursorPosition", at("<nada"), 3000, "F8: the first after the cursor")
        compare(Workspace.diagnostics.length, 2, JSON.stringify(Workspace.diagnostics.map(d => d.message)))
        keyClick(Qt.Key_F8)
        tryCompare(editor, "cursorPosition", at("<nope"), 3000, "F8 again: the next")
        keyClick(Qt.Key_F8)
        tryCompare(editor, "cursorPosition", at("<nada"), 3000, "past the last: the first")
        keyClick(Qt.Key_F8, Qt.ShiftModifier)
        tryCompare(editor, "cursorPosition", at("<nope"), 3000, "Shift+F8: before the first, the last")
    }
    // CP-18: a package's problems. One a call of the project's leads to is at that call (F8 goes
    // there); one with no such call (a template's warning) says which package, and neither the
    // status bar, F8 nor openFile opens the package's file (it had opened, empty, and taken typing).
    function writePackage() {
        const root = "packages/preview/checks/0.1.0/"
        AppTest.writeFile(AppTest.dataFolder(), root + "typst.toml",
                          "[package]\nname = \"checks\"\nversion = \"0.1.0\"\nentrypoint = \"lib.typ\"\n")
        AppTest.writeFile(AppTest.dataFolder(), root + "lib.typ",
                          "#let template(body) = {\n  set text(font: \"No Such Font typstuff\")\n  body\n}\n"
                          + "#let positive(n) = {\n  assert(n > 0, message: \"needs a positive number\")\n  [#n]\n}\n")
    }
    function test_a_packages_problems_are_never_opened_in_the_package() {
        writePackage()
        const first = findChild(editor, "firstError")
        setText("#import \"@preview/checks:0.1.0\": template, positive\n#show: template\n" + mainText, 0)
        tryVerify(() => first.visible && first.text.indexOf("(in @preview/checks:0.1.0/lib.typ)") >= 0, 8000, first.text)
        mouseClick(first)
        compare(editor.path, "main.typ", "the click lists the problems, it opens no package")
        keyClick(Qt.Key_Escape)
        place(0)
        keyClick(Qt.Key_F8)
        settle()
        compare(editor.path, "main.typ", "F8 never goes into a package")
        verify(!win.openFile("@preview/checks:0.1.0/lib.typ", 3), "a package's file is not opened")
        compare(editor.path, "main.typ")
        setText(text().replace("First paragraph", "First #positive(-1) paragraph"), 0)
        tryVerify(() => Workspace.errorCount > 0, 8000)
        const error = Workspace.diagnostics.find(d => d.error)
        compare(error.path, "main.typ", JSON.stringify(error))
        verify(error.start <= at("positive(-1)") && error.end > at("positive(-1)"), "at the call: " + JSON.stringify(error))
        keyClick(Qt.Key_F8)
        tryVerify(() => cursor() === error.start, 3000, "F8: the call, in main.typ")
    }
    // A path the project has no text for, shown all the same (a package's, a file just removed):
    // nothing is typed into it.
    function test_no_typing_into_a_file_the_project_has_not() {
        win.currentFile = "@preview/checks:0.1.0/lib.typ"
        tryCompare(editor, "path", "@preview/checks:0.1.0/lib.typ", 3000)
        verify(editor.textArea.readOnly, "read only")
        editor.forceEditorFocus()
        keyClick(Qt.Key_A)
        settle()
        compare(text(), "", "nothing typed")
        win.currentFile = "main.typ"
        tryCompare(editor, "path", "main.typ", 3000)
        verify(!editor.textArea.readOnly, "a project file takes typing again")
    }
    // CP-19: a stray $ takes the next formula's $ as its closer, and Typst finds the last $
    // unclosed, two paragraphs on: the error is marked at the stray one.
    function test_a_stray_dollar_is_marked_where_it_is() {
        setText("= Intro\n\nFirst $x$ and $y here.\n\nSecond $z$ paragraph.\n", 0)
        tryVerify(() => Workspace.errorCount > 0, 5000)
        const d = Workspace.diagnostics[0]
        compare(d.start, text().indexOf("$y"), JSON.stringify(d))
        compare(d.line, 3)
        verify(d.hints.indexOf("line 5") >= 0, "where Typst found it: " + d.hints)
        verify(editor.errorMarks.errorLines.indexOf(3) >= 0, "the mark by line 3: " + JSON.stringify(editor.errorMarks.errorLines))
    }
    // NV-16: the section the cursor is in, after the file's name in the top bar.
    function test_the_top_bar_names_the_cursors_section() {
        const section = findChild(win, "cursorSection")
        tryVerify(() => Workspace.outline.length > 0, 3000)
        place(after("First paragraph"))
        tryVerify(() => section.visible && section.text.indexOf("Intro") >= 0, 3000, section.text)
        place(after("Second paragraph"))
        tryVerify(() => section.text.indexOf("Methods") >= 0, 3000, section.text)
        openFile("part.typ")
        place(text().indexOf("End of the part"))
        tryVerify(() => section.text.indexOf("Part heading") >= 0, 3000, "in another file, its own: " + section.text)
    }
    // NV-17: going to another file (Files, Ctrl+Tab), the pages go to its cursor's place.
    function test_the_pages_follow_a_file_change() {
        openFile("part.typ")
        place(text().indexOf("End of the part"))
        settle()
        openFile("main.typ")
        settle()
        const top = preview.pageList.contentY
        win.openFile("part.typ") // as the Files panel does: no place given
        tryCompare(editor, "path", "part.typ", 3000)
        tryVerify(() => preview.pageList.contentY > top + 100, 3000, "the pages went to the end of the part: " + preview.pageList.contentY)
        const shown = Workspace.carets.caretAt("part.typ", editor.cursorPosition)
        verify(shown.page !== undefined, "its place is on the pages")
    }
    // LY-20, LY-22: F6 and Shift+F6 round the rail, the side panel, the source and the pages; a
    // ring on the rail button with the keyboard.
    function test_f6_goes_round_the_areas() {
        const rail = findChild(win, "rail:files").parent
        const within = (item, ancestor) => { for (let i = item; i; i = i.parent) if (i === ancestor) return true; return false }
        keyClick(Qt.Key_F6)
        compare(win.cursorSide, "page", "from the source: the pages")
        keyClick(Qt.Key_F6)
        tryVerify(() => within(win.activeFocusItem, rail), 2000, "then the rail")
        verify(win.activeFocusItem.border.width > 0, "a ring on the button with the keyboard")
        keyClick(Qt.Key_Down)
        verify(within(win.activeFocusItem, rail), "Down goes along the rail")
        keyClick(Qt.Key_F6)
        tryVerify(() => within(win.activeFocusItem, win.sidePanelItem), 2000, "then the side panel")
        keyClick(Qt.Key_F6)
        tryVerify(() => editor.editorFocused && win.cursorSide === "source", 2000, "then the source")
        keyClick(Qt.Key_F6, Qt.ShiftModifier)
        tryVerify(() => within(win.activeFocusItem, win.sidePanelItem), 2000, "Shift+F6: back to the panel")
        keyClick(Qt.Key_F6)
        tryVerify(() => editor.editorFocused, 2000)
    }
    // LY-21: Alt and a menu's letter opens it.
    function test_alt_letters_open_the_menus() {
        for (const [key, name] of [[Qt.Key_F, "File"], [Qt.Key_E, "Edit"], [Qt.Key_V, "View"], [Qt.Key_I, "Insert"], [Qt.Key_H, "Help"]]) {
            const button = findChild(win, "menu:" + name)
            keyClick(key, Qt.AltModifier)
            tryVerify(() => button.menu.visible, 2000, "Alt opens " + name)
            keyClick(Qt.Key_Escape)
            tryVerify(() => !button.menu.visible, 2000)
            editor.forceEditorFocus()
        }
        compare(text(), mainText, "nothing typed")
    }
    // LY-23: the side panels share one width, kept in the settings when dragged.
    function test_one_width_for_the_side_panels() {
        const width = Workspace.settings.sidePanelWidth
        try {
            const widths = []
            for (const name of ["files", "outline", "search", "style", "history"]) {
                win.showPanel(name)
                settle(50)
                widths.push(win.sidePanelItem.width)
            }
            verify(widths.every(w => w === widths[0]), "one width: " + widths)
            win.showPanel("files")
            const grip = findChild(win, "panelResizer")
            mousePress(grip, 3, 100)
            mouseMove(grip, 63, 100)
            mouseRelease(grip, 63, 100)
            tryVerify(() => Math.abs(win.sidePanelItem.width - (widths[0] + 60)) <= 1, 2000, "wider by the drag: " + win.sidePanelItem.width)
            compare(Workspace.settings.sidePanelWidth, widths[0] + 60, "kept")
            win.showPanel("outline")
            settle(50)
            compare(win.sidePanelItem.width, widths[0] + 60, "and the other panels have it")
            mousePress(grip, 3, 100)
            mouseMove(grip, -800, 100)
            mouseRelease(grip, -800, 100)
            compare(Workspace.settings.sidePanelWidth, 180, "never narrower than 180")
        } finally {
            Workspace.settings.sidePanelWidth = width
            win.showPanel("files")
        }
    }
}
