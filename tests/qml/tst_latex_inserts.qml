import QtQuick
import QtTest
import "../../src/ui/qml/LatexInserts.js" as LatexInserts

// ED-25 to ED-28, PR-18 in a LaTeX article: what the Insert menu writes.
TestCase {
    name: "LatexInserts"

    readonly property var bare: ({ theorems: [], amsthm: false, graphicx: false })

    function test_a_theorem_with_its_label_and_definition() {
        const lemma = LatexInserts.theorem("lemma", bare, "", ["lem:1"])
        compare(lemma.text, "\\begin{lemma}\\label{lem:2}\n\n\\end{lemma}")
        compare(lemma.cursor, lemma.text.indexOf("\n") + 1, "the statement first")
        compare(lemma.stops[0], { start: lemma.text.indexOf("2}"), end: lemma.text.indexOf("2}") + 1 }, "then the label's number")
        compare(lemma.preamble, "\\newtheorem{lemma}{Lemma}")
        const own = LatexInserts.theorem("lemma", { theorems: ["lemma"] }, "x > 0", [])
        compare(own.text, "\\begin{lemma}\\label{lem:1}\nx > 0\n\\end{lemma}", "the selection as its statement")
        verify(own.preamble === undefined, "the project defines it")
    }
    function test_a_proof_and_an_equation() {
        compare(LatexInserts.proof(bare, "").preamble, "\\usepackage{amsthm}")
        verify(LatexInserts.proof({ amsthm: true }, "").preamble === undefined)
        const eq = LatexInserts.equation(["eq:1"], "")
        compare(eq.text, "\\begin{equation}\n  \n  \\label{eq:2}\n\\end{equation}")
    }
    function test_what_the_document_needs_goes_before_its_body() {
        const text = "\\documentclass{article}\n\\begin{document}\nx\n\\end{document}"
        compare(LatexInserts.preambleEdit(text, "\\usepackage{amsthm}"), { at: text.indexOf("\\begin{document}"), text: "\\usepackage{amsthm}\n" })
        compare(LatexInserts.preambleEdit("\\usepackage{amsthm}\n\\begin{document}", "\\usepackage{amsthm}"), null, "there already")
        compare(LatexInserts.preambleEdit("\\section{A}", "\\usepackage{amsthm}"), null, "a chapter's file")
        compare(LatexInserts.preambleEdit(text, ""), null)
    }
    function test_citations_references_and_notes() {
        compare(LatexInserts.filled("\\cite", "e"), { text: "~\\cite{}", cursor: 7 })
        compare(LatexInserts.filled("\\ref", " "), { text: "\\ref{}", cursor: 5 })
        compare(LatexInserts.citeBetween("e", "a", "knuth84"), "~\\cite{knuth84} ")
        const frame = "\\begin{frame}\nA\n"
        verify(LatexInserts.inFrame(frame, frame.length))
        verify(!LatexInserts.inFrame(frame + "\\end{frame}\n", frame.length + 12))
        compare(LatexInserts.speakerNote("", true), { text: "\\note{}", cursor: 6, replaceLine: true })
        compare(LatexInserts.speakerNote("words", false).text, "\n% NOTE: ")
    }
    function test_an_image_as_a_figure() {
        const f = LatexInserts.figure("images/a.png", "60%", bare)
        verify(f.text.indexOf("\\includegraphics[width=0.6\\linewidth]{images/a.png}") > 0, f.text)
        compare(f.text.slice(f.cursor - 9, f.cursor), "\\caption{")
        compare(f.preamble, "\\usepackage{graphicx}")
        compare(LatexInserts.figure("a.png", undefined, { graphicx: true }).preamble, "")
    }
    // FM-14, FM-10: the toolbar's table and link popover.
    function test_a_table_and_a_link() {
        const t = LatexInserts.table(2, 3)
        compare(t.text, "\\begin{tabular}{lll}\n   &  &  \\\\\n   &  &  \\\\\n\\end{tabular}")
        compare(t.cursor, "\\begin{tabular}{lll}\n  ".length, "in the first cell")
        compare(t.stops.length, 6, "the other cells, then out")
        compare(LatexInserts.table(0, 2), null)
        compare(LatexInserts.link("example.org/a%b", "the site").text, "\\href{https://example.org/a\\%b}{the site}")
        compare(LatexInserts.link("https://x.org", "").text, "\\url{https://x.org}")
        compare(LatexInserts.link("https://x.org", "").preamble, "\\usepackage{hyperref}")
        compare(LatexInserts.link(" ", "t"), null)
    }
}
