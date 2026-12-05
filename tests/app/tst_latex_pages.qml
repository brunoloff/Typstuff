import QtQuick
import QtTest
import Typstuff

// Phase 7 of docs/latex-plan.md (M3): editing a LaTeX project on its pages. Typing, Enter (a
// paragraph, an item, a table's row) and Shift+Enter (PG-01, PG-12, PG-13), Backspace over a
// dash (PG-16); the math lens over inline, display and environment math (ML-01, ML-03, ML-04,
// ML-09), its label; the link card (LK-01, LK-02, LK-04, LK-07); the dock's path (PD). Only in a
// build with LaTeX's engine (TYPSTUFF_LATEX).
AppCase {
    name: "LatexPages"

    readonly property string doc:
        "\\documentclass{article}\n\\usepackage{amsmath}\n\\usepackage{hyperref}\n\\begin{document}\n"
        + "\\section{Intro}\nFirst words here --- and \\emph{more words} too.\n\n"
        + "Inline $x+1$ and display \\[ a^2 \\] done.\n\n"
        + "\\begin{equation}\n  E = mc^2 \\label{eq:e}\n\\end{equation}\n\n"
        + "\\begin{itemize}\n  \\item One\n\\end{itemize}\n\n"
        + "\\begin{tabular}{ll}\nA & B\n\\end{tabular}\n\n"
        + "See \\href{https://example.org}{the site} after.\n\nBack to \\hyperref[eq:e]{the equation}.\n\nGoal text.\n\n\\end{document}\n"
    readonly property var lens: preview ? preview.mathLens : null
    readonly property var view: lens ? lens.lensItem : null
    readonly property var card: preview ? preview.linkCard : null

    function initTestCase() {
        if (!AppTest.hasLatexEngine())
            return
        launch()
        folder = AppTest.makeProject({ "main.tex": doc })
        verify(Workspace.openFolder(folder), "the project opens")
        tryCompare(Workspace, "mainFile", "main.tex", 5000)
        tryVerify(() => preview.pageList.count > 0, 60000, "the pages: " + Workspace.compileStatus)
        openFile("main.tex")
    }
    function init() {
        if (!AppTest.hasLatexEngine())
            skip("this build has no LaTeX engine")
        failOnWarning(/TypeError|ReferenceError/)
        if (text() !== doc) {
            setText(doc, 0)
            tryVerify(() => Workspace.compileStatus.startsWith("Compiled in"), 20000, Workspace.compileStatus)
        }
        place(at("Goal"))
        toPage()
    }
    function compiled() {
        tryVerify(() => Workspace.compileStatus.startsWith("Compiled in"), 20000, Workspace.compileStatus)
    }
    function inMarkup() { tryVerify(() => editor.styles.mode === "markup", 2000, "the mode: " + editor.styles.mode) }

    // PG-01, PG-12, PG-13
    function test_typing_and_enter_on_the_pages() {
        place(after("First words"))
        type("X")
        verify(text().indexOf("First wordsX here") >= 0)
        inMarkup()
        press(Qt.Key_Return)
        verify(text().indexOf("First wordsX\n\n here") >= 0, "a new paragraph: " + JSON.stringify(text().slice(60, 130)))
        place(after("Goal"))
        inMarkup()
        press(Qt.Key_Return, Qt.ShiftModifier)
        verify(text().indexOf("Goal\\\\\n text.") >= 0, "a line break: " + JSON.stringify(text().slice(-60)))
    }
    function test_enter_in_an_item_and_a_table_row() {
        place(after("\\item One"))
        inMarkup()
        press(Qt.Key_Return)
        verify(text().indexOf("\\item One\n  \\item \n") >= 0, "a new item")
        place(after("A & B"))
        inMarkup()
        press(Qt.Key_Return)
        verify(text().indexOf("A & B \\\\\n") >= 0, "the row ends: " + JSON.stringify(text()))
    }
    // PG-16: a dash drawn from --- goes whole.
    function test_backspace_takes_a_dash() {
        place(after("here ---"))
        inMarkup()
        press(Qt.Key_Backspace)
        verify(text().indexOf("here  and") >= 0, JSON.stringify(text().slice(60, 120)))
    }

    // ML-01, ML-03: the lens shows what is between the delimiters, whichever they are.
    function test_the_lens_opens_on_math_data() {
        return [
            { tag: "inline $", needle: "x+1", shown: "x+1" },
            { tag: "display \\[", needle: "a^2", shown: " a^2 " },
            { tag: "equation", needle: "mc^2", shown: "\n  E = mc^2 \\label{eq:e}\n" },
        ]
    }
    function test_the_lens_opens_on_math(data) {
        place(at(data.needle, 1))
        tryVerify(() => lens.isOpen, 3000, "the lens opens")
        compare(view.text, data.shown)
    }
    // ML-04, ML-09: an edit in the lens goes between the delimiters, which stay.
    function test_the_lens_edits_between_the_delimiters() {
        place(at("a^2", 1))
        tryVerify(() => lens.isOpen && view.hasFocus, 3000)
        keyClick("b")
        tryVerify(() => text().indexOf("\\[ ab^2 \\]") >= 0, 2000,
                  JSON.stringify(text().slice(text().indexOf("display"), text().indexOf("done"))))
        verify(text().indexOf("\\] done") >= 0, "the closer stays")
    }
    function test_the_lens_knows_an_equations_label() {
        place(at("mc^2", 1))
        tryVerify(() => lens.isOpen, 3000)
        verify(lens.labelled !== null, "its \\label is found")
        compare(lens.labelled.label.name, "eq:e")
    }

    // LK-01, LK-02: the card shows the address and edits it.
    function test_the_link_card_edits_the_address() {
        place(at("the site", 3))
        tryCompare(card, "isOpen", true)
        const field = findChild(card.cardItem, "linkField")
        tryCompare(field, "text", "https://example.org")
        field.forceActiveFocus()
        field.selectAll()
        typeRaw("b.net/a%20b")
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("\\href{https://b.net/a\\%20b}{the site}") >= 0, "https:// added, % escaped: " + JSON.stringify(text().slice(-90)))
    }
    // LK-04
    function test_remove_link_keeps_the_text() {
        place(at("the site", 3))
        tryCompare(card, "isOpen", true)
        card.unlink()
        settle()
        verify(text().indexOf("See the site after.") >= 0, JSON.stringify(text().slice(-80)))
    }
    // LK-07: a selection made a link, its address selected to type.
    function test_new_link_from_a_selection() {
        editor.select(at("Goal text", 0), at("Goal text", 4))
        settle()
        keyClick(Qt.Key_K, Qt.ControlModifier | Qt.ShiftModifier)
        settle()
        verify(text().indexOf("\\href{https://}{Goal}") >= 0, JSON.stringify(text().slice(-60)))
        tryCompare(card, "isOpen", true)
    }

    // The dock's path: LaTeX's commands and environments, named.
    function test_the_dock_names_where_the_cursor_is() {
        place(at("more words", 2))
        const labels = () => preview.pageDock.crumbs.map(c => c.label)
        tryVerify(() => labels().indexOf("Emphasis") >= 0, 3000, JSON.stringify(labels()))
        verify(labels().indexOf("Intro") >= 0, "the section first: " + JSON.stringify(labels()))
        place(after("\\item On"))
        tryVerify(() => labels().indexOf("List") >= 0, 3000, JSON.stringify(labels()))
    }
    // LK-06: \\hyperref's Go to lands on what its label marks: the equation, not the \\label.
    function test_hyperref_goes_to_the_labelled_equation() {
        place(at("the equation", 3))
        tryVerify(() => card.isOpen && card.labelTarget !== null, 3000, "the link card and its target")
        compare(card.labelTarget.path, "main.tex")
        compare(card.labelTarget.position, at("\\begin{equation}"), "the environment's start")
    }
}
