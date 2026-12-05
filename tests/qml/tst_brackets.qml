import QtQuick
import QtTest
import "../../src/ui/qml/Brackets.js" as Brackets

// Brackets and quotes typed in pairs in the source: the closer with the opener, stepped over when
// typed before it, both gone with one Backspace, a selection wrapped; not before a word.
TestCase {
    name: "Brackets"

    // The text and cursor after typing ch at the selection [start, end), or null for the usual;
    // closers: those put in before ({ch, tail}).
    function after(text, start, end, ch, closers) {
        const edit = Brackets.typed(text, start, end, ch, closers)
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
        compare(after("#slide()", 7, 7, ")", [{ ch: ")", tail: "" }]), { text: "#slide()", cursor: 8, selected: null })
        compare(after("$x$ is", 2, 2, "$", [{ ch: "$", tail: " is" }]).cursor, 3, "the math's closing $")
        compare(after("\"a\"", 2, 2, "\"", [{ ch: "\"", tail: "" }]).cursor, 3)
    }
    // Only a closer it put in: one already in the text (a stray $ on the line, a call's
    // parenthesis) is typed as usual; and a closer put in on another line, or whose line changed
    // after it, is no longer its own.
    // ch typed a key at a time at `cursor`, as SourceText does it (the closers put in kept).
    function typeAll(text, cursor, keys) {
        let closers = []
        for (const ch of keys) {
            const edit = Brackets.typed(text, cursor, cursor, ch, closers)
            if (edit) {
                text = text.slice(0, edit.from) + edit.text + text.slice(edit.to)
                cursor = edit.cursor
                closers = Brackets.liveClosers(text, cursor, closers).concat(edit.closer ? [edit.closer] : [])
            } else {
                text = text.slice(0, cursor) + ch + text.slice(cursor)
                cursor += 1
            }
        }
        return text
    }
    function test_a_closer_already_there_is_typed_as_usual() {
        compare(after("#slide()", 7, 7, ")"), null)
        compare(after("$x$", 2, 2, "$"), null, "no closer put in: the $ typed")
        compare(after("f()\ng()", 6, 6, ")", [{ ch: ")", tail: "" }]).cursor, 7, "its own line's")
        compare(after("f() x", 2, 2, ")", [{ ch: ")", tail: "" }]), null, "the line changed after it")
        const put = Brackets.typed("lie in .", 7, 7, "$", [])
        compare(put.closer, { ch: "$", tail: "." }, "the closer put in, followed by the line's rest")
        compare(Brackets.liveClosers("a $$.", 3, [put.closer]), [put.closer])
        compare(Brackets.liveClosers("a $.", 3, [put.closer]), [], "gone with its $")
    }
    // A stray $ earlier on the line: typing an interval still gives what was typed.
    function test_typing_an_interval_after_a_stray_dollar() {
        compare(typeAll("a $ b and c", 10, "$[0, 1]$"), "a $ b and $[0, 1]$c")
    }
    // Before other math, with a stray $ before it on the line, as typed: no $ vanishes (stepped
    // over) and none comes extra (paired).
    function test_typing_an_interval_before_other_math() {
        compare(typeAll("a $ b and $y$", 10, "$[0, 1]$"), "a $ b and $[0, 1]$$y$")
        compare(typeAll("lie in $x$.", 7, "$[0, 1]$"), "lie in $[0, 1]$$x$.")
        compare(typeAll("lie in .", 7, "$[0, 1]$"), "lie in $[0, 1]$.")
        compare(typeAll("#proof[In ]", 10, "$[0, 1]$"), "#proof[In $[0, 1]$]")
    }
    function test_pairs_only_before_spaces_closers_and_punctuation() {
        compare(after("f($)", 2, 2, "[").text, "f([]$)", "before a $")
        compare(after("a $b", 2, 2, "$"), null, "a $ before a $")
        compare(after("a \"b", 2, 2, "\""), null)
        compare(after("a #b", 2, 2, "("), null, "before code")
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
    // On the pages: never a closer alone. After `]` what shows before it goes, inside; after an
    // empty pair, a formula's or a call's end the cursor only steps in; right inside an empty pair
    // both go; an escaped `\]` shows, and goes as any character.
    function test_page_backspace_next_to_brackets() {
        const t = "#only(5)[probe] x"
        compare(Brackets.pageBackspaced(t, 15), { from: 13, to: 14, cursor: 13 })
        compare(Brackets.pageBackspaced("#a[#b[xy]]", 10), { from: 7, to: 8, cursor: 7 }, "nested")
        compare(Brackets.pageBackspaced("#only(5)[]", 10), { from: 9, to: 9, cursor: 9 }, "after an empty pair")
        compare(Brackets.pageBackspaced("#only(5)[]", 9), { from: 8, to: 10, cursor: 8 }, "inside one")
        compare(Brackets.pageBackspaced("#a[$x$]", 7), { from: 6, to: 6, cursor: 6 }, "a formula's end")
        compare(Brackets.pageBackspaced("a \\]", 4), null, "escaped")
        compare(Brackets.pageBackspaced("plain", 5), null)
    }
    function test_latexs_escaped_pairs() {
        const latex = "{}[]$$\\(\\)\\[\\]"
        compare(Brackets.typed("a \\", 3, 3, "(", [], latex).text, "(\\)", "\\( types \\)")
        compare(Brackets.typed("\\", 1, 1, "[", [], latex).text, "[\\]")
        compare(Brackets.typed("\\\\", 2, 2, "(", [], latex), null, "after a line break \\\\")
        compare(Brackets.typed("\\", 1, 1, "{", [], latex), null, "\\{ is an escaped brace")
        compare(Brackets.typed("\\x", 1, 1, "(", [], latex), null, "not before a word")
        compare(Brackets.typed("", 0, 0, "(", [], latex), null, "no plain parentheses")
        compare(Brackets.backspaced("\\(\\)", 2, latex), { from: 0, to: 4 })
        compare(Brackets.backspaced("\\(x\\)", 2, latex), null)
    }
    function test_another_languages_pairs() {
        const latex = "{}[]$$"
        compare(Brackets.typed("", 0, 0, "{", [], latex).text, "{}")
        compare(Brackets.typed("", 0, 0, "(", [], latex), null, "not one of its pairs")
        compare(Brackets.typed("", 0, 0, "\"", [], latex), null)
        compare(Brackets.typed("", 0, 0, "$", [], latex).text, "$$", "a symmetric pair")
        compare(Brackets.backspaced("{}", 1, latex), { from: 0, to: 2 })
        compare(Brackets.backspaced("()", 1, latex), null)
    }
}
