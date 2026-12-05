import QtQuick
import QtTest
import "../../src/ui/qml/LatexFigure.js" as LatexFigure
import "../../src/ui/qml/Cards.js" as Cards

// The LaTeX figure card's reasoning: its image, its width as a share of the line, its placement.
TestCase {
    name: "LatexFigure"

    readonly property string text: "x\n\\begin{figure}[ht]\n  \\centering\n  \\includegraphics[width=0.5\\linewidth]{a.png}\n"
        + "  \\caption{C}\n\\end{figure}\n"
    function figure(t) {
        const start = t.indexOf("\\begin{figure}")
        return { name: "figure", environment: true, range: { start: start, end: t.indexOf("\\end{figure}") + 12 } }
    }
    function applied(t, e) { return t.slice(0, e.from) + e.text + t.slice(e.to) }

    function test_the_image_in_a_figure() {
        const g = LatexFigure.graphicIn(text, figure(text))
        compare(text.slice(g.file.start, g.file.end), "a.png")
        compare(g.at, text.indexOf("\\includegraphics"))
        const none = "\\begin{figure}\\end{figure} \\includegraphics{b.png}"
        compare(LatexFigure.graphicIn(none, figure(none)), null, "not one after the figure")
    }
    function test_widths_as_shares_of_the_line() {
        compare(LatexFigure.widthPercent("0.5\\linewidth"), 50)
        compare(LatexFigure.widthPercent("\\textwidth"), 100)
        verify(isNaN(LatexFigure.widthPercent("4cm")))
        compare(LatexFigure.widthText(80), "0.8\\linewidth")
        compare(LatexFigure.widthText(100), "\\linewidth")
    }
    function test_the_placement_is_changed_added_and_taken_away() {
        compare(LatexFigure.placementOf(text, figure(text)).value, "ht")
        verify(applied(text, LatexFigure.placementEdit(text, figure(text), "p")).indexOf("\\begin{figure}[p]\n") >= 0)
        verify(applied(text, LatexFigure.placementEdit(text, figure(text), "")).indexOf("\\begin{figure}\n") >= 0)
        compare(LatexFigure.placementEdit(text, figure(text), "ht"), null)
        const bare = "\\begin{figure}\nx\\end{figure}"
        compare(applied(bare, LatexFigure.placementEdit(bare, figure(bare), "h")), "\\begin{figure}[h]\nx\\end{figure}")
    }
    function test_the_card_for_a_figure() {
        const fig = figure(text)
        const info = calls => ({ calls: calls, reference: null, labelled: null })
        compare(Cards.chooseCard(info([fig]), [], [], "latex"), "figure")
        compare(Cards.chooseCard(info([{ name: "\\caption" }, fig]), [], [], "latex"), "figure")
        compare(Cards.chooseCard(info([{ name: "\\emph" }, fig]), [], [], "latex"), "")
        compare(Cards.cardForCall("figure", "latex", fig), "figure")
    }
}
