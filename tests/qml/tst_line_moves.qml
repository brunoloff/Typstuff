import QtQuick
import QtTest
import "../../src/ui/qml/LineMoves.js" as LineMoves

// Alt+Up and Alt+Down as text: lines move past their neighbours; across a blank line a block
// trades places with the whole paragraph there, the blank line staying between (paragraphs never
// merge); on the pages the block is the cursor's paragraph or list item.
TestCase {
    name: "LineMoves"

    readonly property string doc: "A one.\nA two.\n\nB one.\n\n- x\n- y\n"

    // The text after the move, and how far the selection went.
    function moved(text, from, to, direction, paragraph) {
        const edit = LineMoves.move(text, from, to, direction, paragraph)
        if (!edit)
            return null
        return { text: text.slice(0, edit.from) + edit.text + text.slice(edit.to), shift: edit.shift }
    }

    function test_a_line_moves_within_its_paragraph() {
        const r = moved(doc, 1, 1, 1, false) // in "A one."
        compare(r.text, "A two.\nA one.\n\nB one.\n\n- x\n- y\n")
        compare(r.shift, "A two.\n".length)
    }
    function test_a_whole_paragraph_passes_the_next_one() {
        const at = doc.indexOf("B one.")
        compare(moved(doc, at, at, -1, false).text, "B one.\n\nA one.\nA two.\n\n- x\n- y\n",
                "past the paragraph above, the blank line between")
    }
    function test_part_of_a_paragraph_moves_a_line_at_a_time() {
        const at = doc.indexOf("A two.")
        compare(moved(doc, at, at, 1, false).text, "A one.\n\nA two.\nB one.\n\n- x\n- y\n")
    }
    function test_on_the_pages_the_whole_paragraph_moves() {
        const r = moved(doc, 2, 2, 1, true)
        compare(r.text, "B one.\n\nA one.\nA two.\n\n- x\n- y\n")
        compare(r.shift, "B one.\n\n".length)
        const back = moved(r.text, r.text.indexOf("A one."), r.text.indexOf("A one."), -1, true)
        compare(back.text, doc, "and back up")
    }
    function test_a_list_item_moves_alone() {
        const at = doc.indexOf("- y")
        compare(moved(doc, at, at, -1, true).text, "A one.\nA two.\n\nB one.\n\n- y\n- x\n")
    }
    function test_selected_lines_move_together() {
        const r = moved(doc, 0, doc.indexOf("\n\n") + 1, 1, false) // both A lines, to the newline
        compare(r.text, "B one.\n\nA one.\nA two.\n\n- x\n- y\n", "a whole paragraph selected")
    }
    function test_at_the_ends_nothing_moves() {
        compare(LineMoves.move(doc, 0, 0, -1, false), null, "the first line")
        compare(LineMoves.move("one\ntwo", 5, 5, 1, true), null, "the last line")
    }
    // On the pages an item or paragraph stays inside its slide; the slide's own lines stay put.
    function test_on_the_pages_moves_stay_inside_calls() {
        const slide = "#slide(title: [Four])[\n- a\n- b\n]\n#slide(title: [Five])[\nSome text\n]\n"
        compare(LineMoves.move(slide, slide.indexOf("- b"), slide.indexOf("- b"), 1, true), null, "past the closing ]")
        compare(LineMoves.move(slide, slide.indexOf("- a"), slide.indexOf("- a"), -1, true), null, "past the opening line")
        const title = slide.indexOf("Five")
        compare(LineMoves.move(slide, title, title, -1, true), null, "the slide's first line alone")
        compare(LineMoves.move(slide, slide.indexOf("Some"), slide.indexOf("Some"), -1, true), null,
                "a paragraph in a slide is not taken with the slide's lines")
        verify(LineMoves.move(slide, slide.indexOf("- b"), slide.indexOf("- b"), -1, true) !== null, "inside, it moves")
        verify(LineMoves.move("#f(\n\"(\"\n)", 0, 0, 1, false) !== null, "in the source anything moves")
        compare(LineMoves.depth("#text(\")\")[x] // (["), 0, "strings and comments left out")
    }
    // A paragraph above that opens a slide is passed a line at a time, not jumped over.
    function test_a_slide_opening_is_not_jumped() {
        const t = "#slide(title: [T])[\n\n#pause\n\nIt is a game.\n\n]\n"
        const at = t.indexOf("It is")
        const once = moved(t, at, at, -1, false)
        compare(once.text, "#slide(title: [T])[\n\nIt is a game.\n\n#pause\n\n]\n", "past #pause, a paragraph")
        const twice = moved(once.text, once.text.indexOf("It is"), once.text.indexOf("It is"), -1, false)
        compare(twice.text, "#slide(title: [T])[\nIt is a game.\n\n\n#pause\n\n]\n", "then a line: into the blank line")
        const p = once.text.indexOf("It is")
        compare(LineMoves.move(once.text, p, p, -1, true), null, "on the pages it stays in the slide")
    }
    function test_blank_lines_only_swap_with_a_line() {
        compare(moved("a\n\nb", 2, 2, 1, false).text, "a\nb\n", "a blank line passes one line")
    }
    // In a list revealed by #pause lines an item trades places with the next item past them; the
    // pauses stay, so each step still shows one more item (round 25, a1: Alt+Up moved the #pause).
    readonly property string paused: "#slide[\n- Define\n#pause\n- Prove\n#pause\n\n- Wrap up\n]\n"
    function test_an_item_passes_the_pauses_to_the_next_item() {
        const prove = paused.indexOf("Prove")
        const up = moved(paused, prove, prove, -1, false)
        compare(up.text, "#slide[\n- Prove\n#pause\n- Define\n#pause\n\n- Wrap up\n]\n")
        compare(up.shift, -"- Define\n#pause\n".length)
        compare(moved(paused, prove, prove, 1, true).text, "#slide[\n- Define\n#pause\n- Wrap up\n#pause\n\n- Prove\n]\n",
                "down, on the pages too, past a blank line as well")
        const last = paused.indexOf("Wrap")
        compare(moved(paused, last, last, 1, false).text, "#slide[\n- Define\n#pause\n- Prove\n#pause\n\n]\n- Wrap up\n",
                "no item past it: a line at a time, as before")
        const plain = "Text.\n#pause\nMore.\n"
        compare(moved(plain, 1, 1, 1, false).text, "#pause\nText.\nMore.\n", "plain lines move as before")
        const long = "- One\n#pause\n- Two\n  goes on\n"
        compare(moved(long, long.indexOf("Two"), long.indexOf("Two"), -1, false).text, "- One\n- Two\n#pause\n  goes on\n",
                "an item of two lines: a line at a time")
    }
    // LaTeX's: % comments, braces and environments; its items are \item lines.
    function test_latexs_lines() {
        compare(LineMoves.depth("see \"quoted // not a comment {", "latex"), 1, "a brace opens, \" and // are text")
        compare(LineMoves.depth("50\\% done % a {comment", "latex"), 0, "an escaped % is no comment")
        compare(LineMoves.depth("\\begin{itemize}", "latex"), 1)
        compare(LineMoves.depth("\\end{itemize}", "latex"), -1)
        compare(LineMoves.depth("\\textbf{a} b", "latex"), 0)
        verify(LineMoves.item("  \\item One", "latex"))
        verify(!LineMoves.item("- One", "latex"))
        const t = "\\begin{itemize}\n\\item One\n\\item Two\n\\end{itemize}\n"
        const at = t.indexOf("Two")
        const e = LineMoves.move(t, at, at, -1, true, "latex")
        compare(t.slice(0, e.from) + e.text + t.slice(e.to), "\\begin{itemize}\n\\item Two\n\\item One\n\\end{itemize}\n")
        const first = t.indexOf("One")
        compare(LineMoves.move(t, first, first, -1, true, "latex"), null, "never out of its environment on the pages")
        const paused = "\\item A\n\\pause\n\\item B\n"
        const p = LineMoves.move(paused, paused.indexOf("B"), paused.indexOf("B"), -1, false, "latex")
        compare(paused.slice(0, p.from) + p.text + paused.slice(p.to), "\\item B\n\\pause\n\\item A\n", "past beamer's \\pause")
    }
    // LaTeX: a heading's line stands alone, and bounds the paragraph under it.
    function test_a_latex_paragraph_under_a_heading() {
        const t = "\\begin{document}\n\\section{A}\nFirst one.\n\nSecond one.\n\nThird.\n"
        const at = t.indexOf("First")
        const e = LineMoves.move(t, at, at, 1, true, "latex")
        compare(t.slice(0, e.from) + e.text + t.slice(e.to), "\\begin{document}\n\\section{A}\nSecond one.\n\nFirst one.\n\nThird.\n")
        compare(LineMoves.paragraphOf(t.split("\n"), 1, "latex"), [1, 1], "the heading alone")
    }
}
