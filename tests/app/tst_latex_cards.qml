import QtQuick
import QtTest
import Typstuff

// Phase 12 of docs/latex-plan.md, the cards deferred from phase 8 in a LaTeX project: the
// spacer markers (WG-02), the generated parts' card (WG-10), the label chip on headings
// (WG-06), and a click on a figure's image going to its \includegraphics (PG-20). Only in a
// build with LaTeX's engine (TYPSTUFF_LATEX).
AppCase {
    name: "LatexCards"

    readonly property string doc:
        "\\documentclass{article}\n\\usepackage{graphicx}\n\\begin{document}\n\\tableofcontents\n\n"
        + "\\section{Intro}\\label{sec:intro}\nFirst words.\n\n\\vspace{1cm}\n\nAfter the space.\n\n"
        + "\\begin{figure}[htbp]\n  \\centering\n  \\includegraphics[width=4cm]{figure.png}\n"
        + "  \\caption{A picture.}\\label{fig:pic}\n\\end{figure}\n\n\\end{document}\n"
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
}
