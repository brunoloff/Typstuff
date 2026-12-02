import QtQuick
import QtTest
import "../../src/ui/qml/InsertTexts.js" as InsertTexts

// What Insert writes: the project's own theorem functions when it has them, else numbered
// figures that need no package; a numbered equation with a label of its own; a citation to
// complete; a speaker note on a line of its own.
TestCase {
    name: "Inserts"

    readonly property var plain: ({ theorems: [], equationNumbering: false, bibliography: "", bibFiles: [] })
    readonly property var ctheorems: ({ theorems: ["theorem", "proof"], equationNumbering: true, bibliography: "", bibFiles: [] })

    function test_the_projects_own_theorems_when_it_has_them() {
        compare(InsertTexts.theorem("theorem", ctheorems, ""), { text: "#theorem[]", cursor: 9 })
        compare(InsertTexts.proof(ctheorems, "it holds"), { text: "#proof[it holds]", cursor: 16 })
    }
    function test_a_numbered_figure_without_a_package() {
        const t = InsertTexts.theorem("lemma", ctheorems, "")
        verify(t.text.startsWith("#figure(kind: \"lemma\", supplement: [Lemma]"), t.text)
        verify(t.text.indexOf("counter(figure.where(kind: \"lemma\")).display()") > 0, t.text)
        compare(t.text.substring(t.cursor - 1, t.cursor + 1), "__", "the cursor in the italic statement")
        const d = InsertTexts.theorem("definition", plain, "A set")
        verify(d.text.indexOf("_A set_") < 0 && d.text.indexOf("A set") > 0, "definitions are upright: " + d.text)
        compare(d.cursor, d.text.length, "after a selection, the cursor after the insert")
    }
    function test_a_proof_without_a_package_ends_with_a_square() {
        const p = InsertTexts.proof(plain, "")
        compare(p.text, "#block(width: 100%)[_Proof._  #h(1fr) $square$]")
        compare(p.cursor, "#block(width: 100%)[_Proof._ ".length)
    }
    function test_a_numbered_equation_with_a_free_label() {
        compare(InsertTexts.equation(ctheorems, ["eq-1", "fig"], "").text, "$  $ <eq-2>")
        compare(InsertTexts.equation(ctheorems, [], "").cursor, 2)
        const scoped = InsertTexts.equation(plain, [], "x = 1")
        compare(scoped.text, "#[#set math.equation(numbering: \"(1)\"); $ x = 1 $ <eq-1>]",
                "numbered by a set rule kept to it when the project numbers no equations")
    }
    function test_a_citation_to_complete() {
        compare(InsertTexts.citation(" "), { text: "#cite(<)", cursor: 7 })
        compare(InsertTexts.citation("d"), { text: " #cite(<)", cursor: 8 }, "after a word, a space first")
    }
    function test_a_speaker_note_on_a_line_of_its_own() {
        compare(InsertTexts.speakerNote("  "), { text: "// NOTE: ", cursor: 9, replaceLine: true })
        compare(InsertTexts.speakerNote("#slide[x]"), { text: "\n// NOTE: ", cursor: 10, replaceLine: false })
    }
    // Inserts.run takes "insert-..." and the new slides ("slide-new...", SlideCommands').
    function test_every_item_has_an_action() {
        for (const item of InsertTexts.items)
            verify(/^(insert-|slide-new)/.test(item.action) && item.text !== "" && item.icon !== "", JSON.stringify(item))
    }
}
