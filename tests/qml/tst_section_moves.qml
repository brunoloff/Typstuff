import QtQuick
import QtTest
import "../../src/ui/qml/SectionMoves.js" as SectionMoves

// Alt+Up and Alt+Down on a heading's line, and the outline's section moves: the whole section
// (the heading to the next heading of its level or higher) passes the neighbouring section of
// its level, never out of its parent; the blank lines between sections stay.
TestCase {
    name: "SectionMoves"

    readonly property string doc: "#set page()\n\n= A\nA text.\n\n== A1\nA1 text.\n\n== A2\nA2 text.\n\n= B\nB text.\n"

    function moved(text, needle, direction) {
        const at = text.indexOf(needle)
        const edit = SectionMoves.move(text, at, at, direction)
        return edit ? { text: text.slice(0, edit.from) + edit.text + text.slice(edit.to), shift: edit.shift } : null
    }

    function test_a_section_moves_with_its_text_and_subsections() {
        const r = moved(doc, "= A", 1)
        compare(r.text, "#set page()\n\n= B\nB text.\n\n= A\nA text.\n\n== A1\nA1 text.\n\n== A2\nA2 text.\n")
        compare(r.text.indexOf("= A"), doc.indexOf("= A") + r.shift, "the cursor goes with the heading")
        const back = moved(r.text, "= A", -1)
        compare(back.text, doc, "and back up")
    }
    function test_a_subsection_moves_past_its_sibling() {
        const r = moved(doc, "== A2", -1)
        compare(r.text, "#set page()\n\n= A\nA text.\n\n== A2\nA2 text.\n\n== A1\nA1 text.\n\n= B\nB text.\n")
        compare(r.text.indexOf("== A2"), doc.indexOf("== A2") + r.shift)
    }
    function test_never_out_of_its_parent() {
        compare(moved(doc, "== A1", -1), null, "the parent's heading is above")
        compare(moved(doc, "== A2", 1), null, "the parent's next sibling is below")
        compare(moved(doc, "= A", -1), null, "nothing but the preamble above")
        compare(moved(doc, "= B", 1), null, "the text's end")
    }
    function test_only_a_heading_line_is_a_section() {
        const at = doc.indexOf("A text")
        compare(SectionMoves.at(doc, at, at), null, "a paragraph keeps the line rules")
        compare(SectionMoves.at(doc, doc.indexOf("= A"), doc.indexOf("A text")), null, "so does a selection of lines")
        const raw = "```\n= not\n```\n= B\n"
        compare(SectionMoves.at(raw, 5, 5), null, "a line in raw text is no heading")
        const math = "$ a\n= b $\n= C\n"
        compare(SectionMoves.at(math, 5, 5), null, "nor a line of display math")
        const slide = "#slide[\n= T\nx\n]\n#slide[\n= U\ny\n]\n"
        compare(SectionMoves.at(slide, slide.indexOf("= T"), slide.indexOf("= T")), null,
                "a heading in a slide's block runs out of it: the line rules")
    }
    function test_the_last_section_without_a_final_newline() {
        const t = "= A\na\n\n= B\nb"
        compare(moved(t, "= B", -1).text, "= B\nb\n\n= A\na")
    }
    function test_dragged_before_a_later_sibling() {
        const t = "= A\na\n\n= B\nb\n\n= C\nc\n"
        const apply = e => t.slice(0, e.from) + e.text + t.slice(e.to)
        compare(apply(SectionMoves.moveBefore(t, 0, t.indexOf("= C"))), "= B\nb\n\n= A\na\n\n= C\nc\n")
        compare(apply(SectionMoves.moveBefore(t, 0, t.length)), "= B\nb\n\n= C\nc\n\n= A\na\n", "past the last")
        compare(apply(SectionMoves.moveBefore(t, t.indexOf("= C"), 0)), "= C\nc\n\n= A\na\n\n= B\nb\n", "to the top")
        compare(SectionMoves.moveBefore(t, 0, t.indexOf("= B")), null, "dropped on its own place")
    }
    // LaTeX's \section and its kin; a heading in verbatim text is none.
    function test_latexs_sections() {
        const t = "\\section{A}\na\n\\subsection{A1}\nx\n\n\\section*{B}\nb\n"
        const at = t.indexOf("\\section*{B}")
        const edit = SectionMoves.move(t, at, at, -1, "latex")
        compare(t.slice(0, edit.from) + edit.text + t.slice(edit.to),
                "\\section*{B}\nb\n\n\\section{A}\na\n\\subsection{A1}\nx\n", "the blank line stays between")
        compare(SectionMoves.levels(["\\chapter{C}", "  \\paragraph[short]{P}", "\\sectionmark{x}", "= A"], "latex"),
                [2, 6, 0, 0])
        compare(SectionMoves.levels(["\\begin{verbatim}", "\\section{no}", "\\end{verbatim}", "\\section{yes}"], "latex"),
                [0, 0, 0, 3])
        compare(SectionMoves.move(t, at, at, -1), null, "Typst's headings are other lines")
        const doc = "\\section{A}\na\n\n\\section{B}\nb\n\n\\end{document}\n"
        const moved = SectionMoves.move(doc, 0, 0, 1, "latex")
        compare(doc.slice(0, moved.from) + moved.text + doc.slice(moved.to),
                "\\section{B}\nb\n\n\\section{A}\na\n\n\\end{document}\n", "the document's end stays last")
        compare(SectionMoves.move(doc, doc.indexOf("\\end"), doc.indexOf("\\end"), -1, "latex"), null)
    }
}
