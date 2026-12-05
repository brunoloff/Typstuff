import QtQuick
import QtTest
import Typstuff

// Phase 8 of docs/latex-plan.md: the format bar (FM-01, FM-02, FM-04, FM-06, FM-08, FM-14), the
// cards (WG-04, WG-05, WG-08), the style panel (WG-09) and dragging a paragraph by its handle
// (PG-18) in a LaTeX project. Only in a build with LaTeX's engine (TYPSTUFF_LATEX).
AppCase {
    name: "LatexFormat"

    readonly property string doc:
        "\\documentclass[11pt]{article}\n\\usepackage[margin=2cm]{geometry}\n\\begin{document}\n"
        + "\\section{Intro}\\label{sec:intro}\nFirst paragraph here.\n\nSecond paragraph here.\n\n"
        + "Note\\footnote{A small note.} and see \\ref{sec:intro}.\n\nLast words.\n\n\\end{document}\n"
    readonly property var cards: preview ? preview.pageCards : null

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
        toSource()
    }
    function stylesAt(position) {
        place(position)
        editor.refreshStyles()
        tryVerify(() => editor.styles.mode === "markup", 2000)
        return editor.styles
    }

    // FM-02, FM-04, FM-06: Ctrl+B makes a word bold, lights the button, and takes it off again.
    function test_bold_on_and_off() {
        editor.select(at("First"), after("First"))
        keyClick(Qt.Key_B, Qt.ControlModifier)
        settle()
        verify(text().indexOf("\\textbf{First} paragraph") >= 0, JSON.stringify(text().slice(60, 140)))
        tryVerify(() => stylesAt(at("First", 2)).bold, 2000, "the button is lit")
        place(at("First", 2))
        keyClick(Qt.Key_B, Qt.ControlModifier)
        settle()
        verify(text().indexOf("\nFirst paragraph here.") >= 0, "off again: " + JSON.stringify(text().slice(60, 140)))
    }
    // FM-01, FM-08: a heading and a list from the toolbar's paragraph styles.
    function test_paragraph_styles() {
        place(at("Last words"))
        editor.format("heading2")
        settle()
        verify(text().indexOf("\\subsection{Last words.}") >= 0, JSON.stringify(text().slice(-80)))
        editor.format("paragraph")
        settle()
        place(at("Second"))
        editor.format("bullet")
        settle()
        verify(text().indexOf("\\begin{itemize}\n  \\item Second paragraph here.\n\\end{itemize}") >= 0, JSON.stringify(text()))
    }
    // A style that needs a package loads it.
    function test_strike_loads_its_package() {
        editor.select(at("Second"), after("Second"))
        editor.format("strike")
        settle()
        verify(text().indexOf("\\sout{Second}") >= 0)
        verify(at("\\usepackage[normalem]{ulem}") < at("\\begin{document}"), "ulem before the body")
    }
    // FM-14: the toolbar's table, as tabular.
    function test_a_table_from_the_toolbar() {
        place(after("Last words."))
        const bar = findChild(win.contentItem, "formatBar")
        mouseClick(findChild(bar, "tableButton"))
        const grid = findChild(bar, "tableGrid")
        tryVerify(() => grid.opened, 2000)
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("\\begin{tabular}{ll}\n   &  \\\\\n   &  \\\\\n\\end{tabular}") >= 0, JSON.stringify(text().slice(-90)))
    }

    // WG-08: the footnote card edits the note.
    function test_the_footnote_card() {
        toPage()
        place(at("A small", 2))
        tryVerify(() => cards.isOpen && cards.kind === "footnote", 3000, "the footnote card: " + cards.kind)
        const field = findChild(cards.cardContent, "footnoteField")
        tryCompare(field, "text", "A small note.")
        field.text = "A changed note."
        field.forceActiveFocus()
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("\\footnote{A changed note.}") >= 0, JSON.stringify(text()))
    }
    // WG-04: a reference's card.
    function test_the_reference_card() {
        toPage()
        place(at("sec:intro}.", 2))
        tryVerify(() => cards.isOpen && cards.kind === "ref", 3000, "the reference card: " + cards.kind)
    }

    // WG-09: the style panel shows the preamble's settings and edits them.
    function test_the_style_panel() {
        win.showPanel("style")
        const panel = win.sidePanelItem.stylePanel
        const field = () => findChild(panel, "latexSetting:margin")
        tryVerify(() => field() !== null && field().text === "2cm", 3000, "geometry's margin")
        field().text = "3cm"
        field().accepted()
        verify(text().indexOf("\\usepackage[margin=3cm]{geometry}") >= 0, JSON.stringify(text().slice(0, 90)))
        const add = findChild(panel, "latexAdd:class")
        add.text = "a4paper"
        add.accepted()
        verify(text().startsWith("\\documentclass[11pt,a4paper]{article}"), JSON.stringify(text().slice(0, 50)))
        win.showPanel("files")
    }

    // PG-18: a paragraph dragged by its handle.
    function test_drag_a_paragraph_down() {
        toPage()
        const point = position => { const c = caretOf(position); return pagePoint(c.page, c.x + 0.3, c.top + c.height / 2) }
        const p = point(at("First", 3))
        mouseMove(preview.pageMouseArea, p.x, p.y)
        const handle = preview.pageHover.handle
        tryVerify(() => handle.block !== null && findChild(handle, "blockHandle").visible, 3000, "the handle shows")
        const grip = findChild(handle, "blockHandle")
        const start = grip.mapToItem(preview.pageMouseArea, grip.width / 2, grip.height / 2)
        const target = point(at("Second", 3))
        mousePress(grip, grip.width / 2, grip.height / 2)
        mouseMove(grip, grip.width / 2, grip.height / 2 + 5)
        const end = preview.pageMouseArea.mapToItem(grip, start.x, target.y)
        mouseMove(grip, end.x, end.y)
        mouseRelease(grip, end.x, end.y)
        settle()
        verify(text().indexOf("Second paragraph here.\n\nFirst paragraph here.") >= 0, JSON.stringify(text()))
    }
}
