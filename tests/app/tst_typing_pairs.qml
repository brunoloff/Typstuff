import QtQuick
import QtTest
import Typstuff

// ED-24: brackets and dollars typed in pairs, typed a key at a time as a person types them: the
// closers the editor put in are typed over (and only those: a `$` on the line in raw text made a
// typed `$` vanish, stepped over), so "$[0, 1]$" comes out as typed wherever it is typed, in the
// source and on the pages. Backspace on the pages next to brackets never takes a closer alone.
AppCase {
    name: "TypingPairs"

    readonly property string doc: "= Pairs\n\nThe eigenvalues lie in .\n\n#proof[They lie in ]\n\n"
        + "A note.#footnote[With $x$ and ]\n\nBefore the word.\n\nIn `$` raw, then $y$.\n\n"
        + "Then #emph[probe] and #strong[].\n"
    function initTestCase() { openProject({ "main.typ": doc }) }
    function init() {
        setText(doc, 0)
        toSource()
    }
    function typeKeys(keys) {
        for (const ch of keys)
            keyClick(ch === " " ? Qt.Key_Space : ch)
        settle()
    }

    function test_an_interval_typed_in_the_source_data() {
        return [
            { tag: "end of a sentence", before: "lie in ", after: "The eigenvalues lie in $[0, 1]$." },
            { tag: "before a content block's end", before: "They lie in ", after: "#proof[They lie in $[0, 1]$]" },
            { tag: "after math on the line", before: "$x$ and ", after: "#footnote[With $x$ and $[0, 1]$]" },
            { tag: "before a word", before: "Before ", after: "Before $[0, 1]$the word." },
            { tag: "before math, a $ in raw text before", before: "raw, then ", after: "raw, then $[0, 1]$$y$." },
        ]
    }
    function test_an_interval_typed_in_the_source(data) {
        place(after(data.before))
        typeKeys("$[0, 1]$")
        verify(text().indexOf(data.after) >= 0, JSON.stringify(text()))
        compare(text().length, doc.length + "$[0, 1]$".length, "nothing more")
    }
    function test_an_interval_typed_on_the_pages() {
        place(after("lie in "))
        toPage()
        typeKeys("$[0, 1]$")
        settle()
        verify(text().indexOf("The eigenvalues lie in $[0, 1]$.") >= 0, JSON.stringify(text()))
        compare(text().length, doc.length + "$[0, 1]$".length, "nothing more")
    }

    // ED-24: on the pages the brackets show nothing: Backspace right after `]` takes what shows
    // before the cursor, inside them, not the closer (which left "Unclosed delimiter"); after an
    // empty pair the cursor steps in (tests/qml/tst_brackets.qml has the rest).
    function test_backspace_on_the_pages_next_to_brackets_data() {
        return [
            { tag: "after a closer", from: "#emph[probe]", after: "Then #emph[prob] and", cursor: "#emph[prob" },
            { tag: "after an empty pair", from: "#strong[]", after: "and #strong[].", cursor: "#strong[" },
        ]
    }
    function test_backspace_on_the_pages_next_to_brackets(data) {
        place(after(data.from))
        toPage()
        compare(cursor(), after(data.from), "still after " + data.from)
        press(Qt.Key_Backspace)
        verify(text().indexOf(data.after) >= 0, JSON.stringify(text().slice(at("Then"))))
        cursorIs(after(data.cursor), data.tag)
    }
    // In the source the closer shows: Backspace after it takes it, as typed.
    function test_backspace_in_the_source_after_a_closer() {
        place(after("#emph[probe]"))
        press(Qt.Key_Backspace)
        verify(text().indexOf("Then #emph[probe and") >= 0, JSON.stringify(text().slice(at("Then"))))
    }
}
