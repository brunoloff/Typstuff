import QtQuick
import QtTest
import PeerType

// ED-24: brackets and dollars typed in pairs, typed a key at a time as a person types them: the
// closers the editor put in are typed over (and only those: a `$` on the line in raw text made a
// typed `$` vanish, stepped over), so "$[0, 1]$" comes out as typed wherever it is typed, in the
// source and on the pages.
AppCase {
    name: "TypingPairs"

    readonly property string doc: "= Pairs\n\nThe eigenvalues lie in .\n\n#proof[They lie in ]\n\n"
        + "A note.#footnote[With $x$ and ]\n\nBefore the word.\n\nIn `$` raw, then $y$.\n"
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
}
