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

    // A package's theorem (a figure): a call, then a label whose number Tab selects to name it,
    // then out of it.
    function test_the_projects_own_theorems_when_it_has_them() {
        compare(InsertTexts.theorem("theorem", ctheorems, "", ["thm:1"]),
                { text: "#theorem[] <thm:2>", cursor: 9, stops: [{ start: 16, end: 17 }, { start: 18, end: 18 }] })
        compare(InsertTexts.proof(ctheorems, "it holds"), { text: "#proof[it holds]", cursor: 16 })
    }
    // The project's own functions, as defs.typ defines them: `theorem(name: none, body)` makes a
    // block (no label: it cannot be referred to); positional parameters before the statement get
    // brackets of their own; a kind parameter makes the parts the project has no function for.
    readonly property var defs: ({ theorems: ["theorem", "proof"], equationNumbering: true, bibliography: "", bibFiles: [],
                                   helpers: { theorem: { before: [], kind: "", capitalKind: true, referable: false },
                                              proof: { before: [], kind: "", capitalKind: true, referable: false } } })
    function test_the_projects_own_functions_with_their_parameters() {
        compare(InsertTexts.theorem("theorem", defs, "", []), { text: "#theorem[]", cursor: 9, stops: [{ start: 10, end: 10 }] })
        const named = { theorems: ["lemma"], helpers: { lemma: { before: ["title"], kind: "", capitalKind: true, referable: true } } }
        compare(InsertTexts.theorem("lemma", named, "", []),
                { text: "#lemma[][] <lem:1>", cursor: 7, stops: [{ start: 9, end: 9 }, { start: 16, end: 17 }, { start: 18, end: 18 }] })
        const kinds = { theorems: ["theorem"], helpers: { theorem: { before: [], kind: "kind", capitalKind: true, referable: true } } }
        compare(InsertTexts.theorem("lemma", kinds, "x", []).text, "#theorem(kind: \"Lemma\")[x] <lem:1>",
                "a lemma by the theorem function, its kind named; the statement given: no stops")
        kinds.helpers.theorem.capitalKind = false
        compare(InsertTexts.theorem("corollary", kinds, "x", []).text, "#theorem(kind: \"corollary\")[x] <cor:1>")
    }
    // No function for it (defs.typ has no lemma, and its theorem has no kind): a figure of the
    // kind, named in the outline by its supplement, its italic statement with no "__" (an
    // empty emphasis warns), and a label.
    function test_a_numbered_figure_without_a_package() {
        const t = InsertTexts.theorem("lemma", defs, "", ["lem:1"])
        verify(t.text.startsWith("#figure(kind: \"lemma\", supplement: [Lemma]"), t.text)
        verify(t.text.indexOf("counter(figure.where(kind: \"lemma\")).display()") > 0, t.text)
        verify(t.text.indexOf("__") < 0, t.text)
        compare(t.text.substring(t.cursor - 6, t.cursor + 1), "#emph[]", "the cursor in the italic statement")
        verify(t.text.endsWith("])) <lem:2>"), t.text)
        compare(t.stops, [{ start: t.text.length - 2, end: t.text.length - 1 }, { start: t.text.length, end: t.text.length }],
                "Tab: the label's number, then out")
        const d = InsertTexts.theorem("definition", plain, "A set", [])
        verify(d.text.indexOf("#emph[A set]") < 0 && d.text.indexOf("A set") > 0, "definitions are upright: " + d.text)
        verify(d.text.endsWith(" <def:1>"), d.text)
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
        compare(InsertTexts.equation(ctheorems, [], "").stops, [{ start: 6, end: 10 }, { start: 11, end: 11 }], "Tab: the label, then out")
        compare(InsertTexts.proof(ctheorems, "").stops, [{ start: 8, end: 8 }], "Tab: out of the proof")
        compare(InsertTexts.proof(ctheorems, "x").stops, undefined, "the statement given: no Tab stops")
        const scoped = InsertTexts.equation(plain, [], "x = 1")
        compare(scoped.text, "#[#set math.equation(numbering: \"(1)\"); $ x = 1 $ <eq-1>]",
                "numbered by a set rule kept to it when the project numbers no equations")
    }
    // A project's theorem with a name parameter: the statement first, then the name (none, to
    // type over), then out.
    function test_a_theorems_name_after_its_statement() {
        const named = { theorems: ["theorem"], helpers: { theorem: { before: [], kind: "", capitalKind: true, referable: false, named: "name" } } }
        const t = InsertTexts.theorem("theorem", named, "", [])
        compare(t.text, "#theorem(name: none)[]")
        compare(t.cursor, t.text.length - 1, "the statement first")
        compare(t.stops, [{ start: 15, end: 19 }, { start: t.text.length, end: t.text.length }], "then `none`, then out")
        compare(InsertTexts.theorem("theorem", named, "Given.", []).text, "#theorem[Given.]", "a statement given: no name")
    }
    // A new entry's citation: apart from the words around it; not in math, code or raw text.
    function test_a_new_entrys_citation() {
        compare(InsertTexts.citeBetween("e", "b", "doe2020"), " @doe2020 ")
        compare(InsertTexts.citeBetween(" ", ".", "doe2020"), "@doe2020")
        compare(InsertTexts.citeBetween("(", "é", "x"), "@x ", "a letter with an accent is a word's")
        compare(InsertTexts.citeBetween("", "", "x"), "@x")
        compare(InsertTexts.notCitedIn("markup"), "")
        compare(InsertTexts.notCitedIn("math"), "the cursor is in math")
        compare(InsertTexts.notCitedIn("code"), "the cursor is in code")
    }
    function test_a_citation_to_complete() {
        compare(InsertTexts.citation(" "), { text: "#cite(<)", cursor: 7 })
        compare(InsertTexts.citation("d"), { text: " #cite(<)", cursor: 8 }, "after a word, a space first")
    }
    // A new entry's key: the first author's surname (before the comma, else the last word),
    // letters only, then the year; nothing without letters.
    function test_a_bibliography_key_from_author_and_year() {
        compare(InsertTexts.suggestedKey("Lovász, László and Winkler, Peter", "1995"), "lovasz1995")
        compare(InsertTexts.suggestedKey("Donald E. Knuth", "1984"), "knuth1984")
        compare(InsertTexts.suggestedKey("O'Neil, Pat", ""), "oneil")
        compare(InsertTexts.suggestedKey("", "1984"), "", "no author: no key")
        compare(InsertTexts.bibFieldsOf("inproceedings"), ["booktitle", "pages"])
        compare(InsertTexts.bibFieldsOf("misc"), [])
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
    // The toolbar's table grid and link popover.
    function test_a_table_of_any_size() {
        compare(InsertTexts.table(1, 3), { text: "#table(\n  columns: 3,\n  [], [], [],\n)", cursor: 25,
                                            stops: [{ start: 29, end: 29 }, { start: 33, end: 33 }, { start: 37, end: 37 }] })
        const t = InsertTexts.table(3, 2)
        compare(t.text.split("[], []").length - 1, 3, "three rows of two")
        compare(t.stops.length, 6, "Tab: the other five cells, row by row, then out")
        compare(t.stops[5].start, t.text.length)
        compare(InsertTexts.table(0, 2), null, "no rows: nothing")
    }
    function test_a_link_from_address_and_text() {
        compare(InsertTexts.link("example.org", "the site").text, "#link(\"https://example.org\")[the site]")
        compare(InsertTexts.link("https://x.org/a\"b", "").text, "#link(\"https://x.org/a\\\"b\")", "the address alone, quoted")
        compare(InsertTexts.link("<intro>", "").text, "#link(<intro>)[]", "a label stays a label")
        compare(InsertTexts.link("x.org", "a [b]").text, "#link(\"https://x.org\")[a \\[b\\]]", "brackets escaped")
        compare(InsertTexts.link("  ", "text"), null, "no address: nothing")
        const l = InsertTexts.link("x.org", "t")
        compare(l.cursor, l.text.length)
    }
    // In a deck its new slides (and the speaker note) come first, after a line what both have
    // (no theorems nor proofs, round 25); an article has only its own.
    function test_menu_order_for_a_deck_and_an_article() {
        const deck = InsertTexts.ordered(true)
        compare(deck[0].action, "slide-new")
        const line = deck.findIndex(i => i.separator)
        verify(deck.slice(0, line).every(i => InsertTexts.forDecks(i)), "the deck's first")
        compare(deck[line + 1].action, "insert-equation")
        verify(!deck.some(i => /theorem|lemma|corollary|definition|proof/.test(i.action ?? "")), "no article's own in a deck")
        verify(deck.some(i => i.action === "insert-citation"), "citations in a deck too")
        const article = InsertTexts.ordered(false)
        compare(article[0].action, "insert-theorem")
        compare(deck.length, InsertTexts.items.filter(i => !InsertTexts.forArticles(i)).length + 1, "the rest in a deck")
        compare(article.filter(i => i.separator || InsertTexts.forDecks(i)).length, 0, "no slides, no notes, no line")
        compare(article.length, InsertTexts.items.filter(i => !InsertTexts.forDecks(i)).length)
    }
}
