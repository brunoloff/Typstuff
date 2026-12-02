import QtQuick
import QtTest
import "../../src/ui/qml/StyleScopes.js" as StyleScopes

// The Style panel's groups: where each set rule applies, and which a later rule overrides.
TestCase {
    name: "StyleScopes"

    function lineOf(text) { return p => text.slice(0, p).split("\n").length }
    // A rule as the engine gives it: its kind, where it starts, its arguments' names.
    function rule(text, needle, name, args) {
        return { name: name, range: { start: text.indexOf(needle) }, items: args.map(a => ({ name: a })) }
    }

    function test_three_alike_rules_the_last_wins() {
        const text = "#set par(justify: true)\n#set text(size: 11pt)\n#set par(justify: false, leading: 1em)\n#set par(justify: true)\n"
        const rules = [rule(text, "#set par(justify: true)", "par", ["justify"]),
                       rule(text, "#set text", "text", ["size"]),
                       rule(text, "#set par(justify: false", "par", ["justify", "leading"]),
                       rule(text, "#set par(justify: true)\n", "par", ["justify"])]
        rules[3].range.start = text.lastIndexOf("#set par(justify: true)")
        const groups = StyleScopes.grouped(text, rules, lineOf(text))
        compare(groups.length, 1)
        compare(groups[0].label, "Whole document, from each rule on")
        const e = groups[0].entries
        verify(e[0].overridden, "the first par rule is overridden")
        compare(e[0].by, 3)
        verify(!e[1].overridden && e[1].replaced.length === 0, "text: nothing else sets it")
        verify(!e[2].overridden, "leading is still its own")
        compare(e[2].replaced, ["justify"])
        compare(StyleScopes.note(e[2]), "justify set again by a later rule (line 4)")
        compare(StyleScopes.note(e[3]), "", "the last one applies")
    }
    function test_a_block_and_a_show_rule_are_scopes_of_their_own() {
        const text = "#set text(size: 11pt)\n#slide[\n  #set text(size: 20pt)\n  Big\n]\n#show heading: set text(size: 14pt)\n"
        const rules = [rule(text, "#set text(size: 11pt)", "text", ["size"]),
                       rule(text, "#set text(size: 20pt)", "text", ["size"]),
                       rule(text, "set text(size: 14pt)", "text", ["size"])]
        const groups = StyleScopes.grouped(text, rules, lineOf(text))
        compare(groups.map(g => g.label), ["Whole document, from each rule on", "Inside #slide (line 2)",
                                           "In heading (show rule, line 6)"])
        verify(!groups[0].entries[0].overridden, "a rule in a block does not override the document's")
    }
    function test_comments_strings_and_raw_open_no_scope() {
        const text = "// a ( here\n#let s = \"[\"\n`{` and #set text(red)"
        compare(StyleScopes.openBracketAt(text, text.indexOf("#set")), null)
        compare(StyleScopes.grouped("", [], p => 1), [])
        compare(StyleScopes.note({ overridden: false, replaced: ["#0"], by: 2 }), "argument 1 set again by a later rule (line 2)")
    }
    function test_a_deck_says_where_its_text_size_is() {
        verify(StyleScopes.deckSizeHint("#import \"@preview/typslides:1.2.0\": *\n").indexOf("font-size") >= 0)
        verify(StyleScopes.deckSizeHint("#import \"@preview/touying:0.5.0\": *\n").indexOf("rule for text") >= 0)
        compare(StyleScopes.deckSizeHint("= An article\n"), "")
    }
}
