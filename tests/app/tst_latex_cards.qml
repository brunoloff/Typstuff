import QtQuick
import QtTest
import Typstuff
import "../../src/ui/qml/Cards.js" as Cards

// Phase 12 of docs/latex-plan.md, the cards deferred from phase 8 in a LaTeX project: the
// spacer markers (WG-02), the generated parts' card (WG-10), the label chip on headings
// (WG-06), a click on a figure's image going to its \includegraphics (PG-20), and the call
// inspector on the commands the engine's catalog describes (WG-01), the figure card (WG-04) and the table strip (WG-03). Only in a build with LaTeX's
// engine (TYPSTUFF_LATEX).
AppCase {
    name: "LatexCards"

    readonly property string doc:
        "\\documentclass{article}\n\\usepackage{graphicx}\n\\usepackage{hyperref}\n\\hypersetup{colorlinks}\n\\begin{document}\n\\tableofcontents\n\n"
        + "\\section{Intro}\\label{sec:intro}\nFirst words.\n\n\\vspace{1cm}\n\nAfter the space.\n\n"
        + "\\begin{figure}[htbp]\n  \\centering\n  \\includegraphics[width=4cm]{figure.png}\n"
        + "  \\caption{A picture.}\\label{fig:pic}\n\\end{figure}\n\n"
        + "\\begin{tabular}{ll}\n  A1 & B1 \\\\\n  A2 & B2 \\\\\n\\end{tabular}\n\n\\end{document}\n"
    readonly property var cards: preview ? preview.pageCards : null

    function initTestCase() {
        if (!AppTest.hasLatexEngine())
            return
        launch()
        folder = AppTest.makeProject({ "main.tex": doc })
        verify(AppTest.copyData("pixel.png", folder, "figure.png"))
        verify(Workspace.openFolder(folder), "the project opens")
        tryVerify(() => preview.pageList.count > 0 && Workspace.errorCount === 0, 60000,
                  "the pages: " + Workspace.compileStatus + " " + JSON.stringify(Workspace.diagnostics))
        openFile("main.tex")
    }
    function init() {
        if (!AppTest.hasLatexEngine())
            skip("this build has no LaTeX engine")
        failOnWarning(/TypeError|ReferenceError/)
        toPage()
    }

    // WG-02: \vspace marked in the margin.
    function test_spacers_are_marked() {
        const markers = cards.markers
        tryVerify(() => markers.places.some(p => p.name === "v"), 3000, JSON.stringify(markers.places))
    }
    // WG-10: \tableofcontents says where its text comes from.
    function test_the_generated_parts_card() {
        place(at("\\tableofcontents", 3))
        tryVerify(() => cards.isOpen && cards.kind === "generated", 3000, "the card: " + cards.kind)
    }
    // WG-06: a heading's label chip shows its \label.
    function test_a_headings_label_chip() {
        place(at("Intro}", 2))
        tryVerify(() => cards.isOpen && cards.kind === "label", 3000, "the card: " + cards.kind)
        const field = findChild(cards.cardContent, "labelField")
        tryCompare(field, "text", "sec:intro")
    }
    // PG-20: a click on the figure's image (above its caption) goes to its \includegraphics.
    function test_a_click_on_an_image() {
        const caption = caretOf(at("A picture"))
        verify(caption.page !== undefined, "the caption shows")
        clickPagePoint(caption.page, caption.x + 20, caption.top - 30)
        tryVerify(() => cursor() > at("\\includegraphics") && cursor() < after("\\includegraphics"), 3000,
                  "in its \\includegraphics: " + cursor() + " vs " + at("\\includegraphics"))
    }
    // WG-01: \hypersetup's keys in the inspector, edited as key=value.
    function test_the_inspector_edits_an_option() {
        place(at("colorlinks", 2))
        tryVerify(() => cards.isOpen && cards.kind === "inspector", 3000, "the card: " + cards.kind)
        compare(cards.call.name, "\\hypersetup")
        verify(cards.call.params.some(p => p.name === "urlcolor"), "the catalog's parameters")
        cards.applyEdit(Cards.setArg(cards.call, "urlcolor", "red", (a, b) => editor.textRange(a, b)))
        settle()
        verify(text().indexOf("\\hypersetup{colorlinks, urlcolor=red}") >= 0, text())
    }
    // WG-04: the figure card sets where the figure floats to and its image's width.
    function test_the_figure_card() {
        place(at("A picture", 2))
        tryVerify(() => cards.isOpen && cards.kind === "figure", 3000, "the card: " + cards.kind)
        const placement = findChild(cards.cardContent, "figurePlacement")
        placement.activated(1) // here
        settle()
        verify(text().indexOf("\\begin{figure}[h]\n") >= 0, text())
        place(at("A picture", 2))
        tryVerify(() => cards.kind === "figure")
        const width = findChild(cards.cardContent, "figureWidth")
        width.value = 60
        width.moved()
        settle()
        verify(/\\includegraphics\[width=0\.6\\linewidth\]\{figure\.png\}/.test(text()), text())
    }
    // WG-03: the table strip on a tabular.
    function test_the_table_strip() {
        place(at("A1", 1))
        tryVerify(() => cards.isOpen && cards.kind === "table", 3000, "the card: " + cards.kind)
        findChild(cards.cardContent, "tableTool:rowBelow").clicked()
        settle()
        verify(/A1 & B1 \\\\\n   & {2}\\\\\n  A2/.test(text()), text())
        place(at("B2", 1))
        findChild(cards.cardContent, "tableTool:header").clicked()
        settle()
        verify(text().indexOf("A1 & B1 \\\\\n  \\hline\n") >= 0, text())
    }
}
