import QtQuick
import QtTest
import "../../src/ui/qml/BlockMoves.js" as BlockMoves
import "../../src/ui/qml/Sentences.js" as Sentences

// A paragraph dragged by its handle on the pages: one edit moving it before or after another
// block, made of Alt+Up / Alt+Down's steps; and the sentence Alt+click selects.
TestCase {
    name: "BlockMoves"

    readonly property string doc: "A one.\nA two.\n\nB one.\n\n- x\n- y\n\nC one.\n"

    function moved(text, position, target) {
        const block = BlockMoves.blockAt(text, position)
        const edit = block ? BlockMoves.moveTo(text, block, target) : null
        return edit ? text.slice(0, edit.from) + edit.text + text.slice(edit.to) : null
    }

    function test_the_block_at_a_place() {
        compare(BlockMoves.blockAt(doc, 2), { from: 0, to: 13, first: 0 }, "the whole paragraph")
        const y = doc.indexOf("- y")
        compare(BlockMoves.blockAt(doc, y + 2), { from: y, to: y + 3, first: 6 }, "a list item alone")
        compare(BlockMoves.blockAt(doc, doc.indexOf("\n\nB") + 1), null, "a blank line is no block")
        compare(BlockMoves.blockAt("#slide[\nText.\n]", 3), null, "nor a slide's own line")
    }
    function test_down_past_a_paragraph_and_further() {
        compare(moved(doc, 2, doc.indexOf("B one")), "B one.\n\nA one.\nA two.\n\n- x\n- y\n\nC one.\n",
                "after the next paragraph, the blank line between")
        compare(moved(doc, 2, doc.indexOf("C one")), "B one.\n\n- x\n- y\n\nC one.\n\nA one.\nA two.\n",
                "after the last, past the list's items")
    }
    function test_up_before_a_block() {
        compare(moved(doc, doc.indexOf("C one"), 0), "C one.\n\nA one.\nA two.\n\nB one.\n\n- x\n- y\n")
        compare(moved(doc, doc.indexOf("- y"), doc.indexOf("- x")), "A one.\nA two.\n\nB one.\n\n- y\n- x\n\nC one.\n",
                "an item before the one above it")
    }
    function test_nothing_to_move() {
        compare(moved(doc, 2, 4), null, "onto itself")
        compare(moved(doc, 2, doc.indexOf("\n\nB") + 1), null, "onto a blank line")
        const slides = "#slide[\nOne.\n]\n\n#slide[\nTwo.\n]\n"
        compare(moved(slides, slides.indexOf("One"), slides.indexOf("Two")), null, "not out of its slide")
    }
    function test_the_shift_is_how_far_the_block_went() {
        const block = BlockMoves.blockAt(doc, 2)
        compare(BlockMoves.moveTo(doc, block, doc.indexOf("B one")).shift, "B one.\n\n".length)
    }

    function sentence(text, needle) {
        const b = Sentences.bounds(text, text.indexOf(needle))
        return text.slice(b.from, b.to)
    }
    function test_sentences() {
        const t = "= Title\n\nFirst one. Second one,\nstill going! Third?\n\n- An item. Its end.\n"
        compare(sentence(t, "irst"), "First one.")
        compare(sentence(t, "cond"), "Second one,\nstill going!", "across a line of the source")
        compare(sentence(t, "ird"), "Third?", "to the paragraph's end")
        compare(sentence(t, "item"), "An item.", "without the item's marker")
        compare(sentence(t, "Its"), "Its end.")
        compare(sentence(t, "itle"), "Title", "a heading without its marker")
        const end = t.indexOf("one.") + 4
        const b = Sentences.bounds(t, end)
        compare(t.slice(b.from, b.to), "First one.", "right after its end mark: the sentence it ends")
        const latex = "\\section{A}\nOne. Two\n\\begin{itemize}\n  \\item An item. More\n\\end{itemize}\n"
        compare(sentence(latex, "Two"), "Two", "LaTeX: an environment's \\begin starts a block")
        compare(sentence(latex, "n item"), "An item.", "without its \\item")
        compare(sentence(latex, "ore"), "More")
    }
    // Dragged in a list revealed by #pause lines: the items trade places, the pauses staying,
    // so no two items end up at one step (round 25, h3).
    function test_a_paused_item_dragged_keeps_the_steps() {
        const text = "#slide[\n- Define\n#pause\n- Prove\n#pause\n#pause\n- Wrap up\n]\n"
        compare(moved(text, text.indexOf("Prove"), text.indexOf("Define")),
                "#slide[\n- Prove\n#pause\n- Define\n#pause\n#pause\n- Wrap up\n]\n")
        compare(moved(text, text.indexOf("Define"), text.indexOf("Wrap")),
                "#slide[\n- Prove\n#pause\n- Wrap up\n#pause\n#pause\n- Define\n]\n", "past two items")
    }
}
