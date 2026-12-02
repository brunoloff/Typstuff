import QtQuick
import QtTest
import "../../src/ui/qml/Brackets.js" as Brackets

// Brackets and quotes typed in pairs in the source: the closer with the opener, stepped over when
// typed before it, both gone with one Backspace, a selection wrapped; not before a word.
TestCase {
    name: "Brackets"

    // The text and cursor after typing ch at the selection [start, end), or null for the usual.
    function after(text, start, end, ch) {
        const edit = Brackets.typed(text, start, end, ch)
        if (!edit)
            return null
        return { text: text.slice(0, edit.from) + edit.text + text.slice(edit.to), cursor: edit.cursor,
                 selected: edit.selectFrom !== undefined ? [edit.selectFrom, edit.selectTo] : null }
    }

    function test_an_opener_types_its_closer() {
        compare(after("#slide", 6, 6, "("), { text: "#slide()", cursor: 7, selected: null })
        compare(after("title: ", 7, 7, "[").text, "title: []")
        compare(after("#let f = x => ", 14, 14, "{").text, "#let f = x => {}")
        compare(after("say ", 4, 4, "\"").text, "say \"\"")
        compare(after("so ", 3, 3, "$").text, "so $$")
        compare(after("f(x) ", 5, 5, "(").text, "f(x) ()", "after a closed pair")
    }
    function test_the_closer_typed_before_it_steps_over() {
        compare(after("#slide()", 7, 7, ")"), { text: "#slide()", cursor: 8, selected: null })
        compare(after("$x$", 2, 2, "$").cursor, 3, "the math's closing $")
        compare(after("\"a\"", 2, 2, "\"").cursor, 3)
    }
    function test_not_before_a_word_nor_after_an_escape() {
        compare(after("word", 0, 0, "("), null)
        compare(after("it", 2, 2, "\""), null, "a quote right after a word")
        compare(after("\\", 1, 1, "$"), null, "an escaped dollar")
        compare(after("a ) b", 2, 2, "]"), null, "a closer not before itself")
        compare(after("x", 1, 1, "a"), null)
    }
    function test_a_quote_or_dollar_after_an_open_one_closes_it() {
        compare(after("$x + y", 6, 6, "$"), null, "the closing $ is typed as it is")
        compare(after("\"one\" and \"two", 14, 14, "\""), null)
    }
    function test_a_selection_is_wrapped() {
        compare(after("see x + y now", 4, 9, "$"), { text: "see $x + y$ now", cursor: 10, selected: [5, 10] })
        compare(after("a b", 2, 3, "["), { text: "a [b]", cursor: 4, selected: [3, 4] })
        compare(after("a b", 2, 3, "x"), null, "other keys replace it as usual")
    }
    function test_backspace_between_a_pair_takes_both() {
        compare(Brackets.backspaced("f()", 2), { from: 1, to: 3 })
        compare(Brackets.backspaced("[]", 1), { from: 0, to: 2 })
        compare(Brackets.backspaced("f(x)", 2), null, "not a pair")
        compare(Brackets.backspaced("()", 0), null, "at the start")
        compare(Brackets.backspaced("(]", 1), null, "not each other's")
    }
}
