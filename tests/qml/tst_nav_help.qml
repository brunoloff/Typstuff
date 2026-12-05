import QtQuick
import QtTest
import "../../src/ui/qml/NavHelp.js" as NavHelp

// ED-20, ED-22: what a place in the source names, Typst's and LaTeX's.
TestCase {
    name: "NavHelp"

    function token(text, needle, offset, language) {
        return NavHelp.tokenAt(text, text.indexOf(needle) + offset, language)
    }

    function test_typsts_tokens() {
        const text = "See @fig:a and <eq> in #include \"ch,1.typ\" with name"
        compare(token(text, "@fig", 2).kind, "ref")
        compare(token(text, "@fig", 2).name, "fig:a")
        compare(token(text, "<eq>", 1).kind, "label")
        compare(token(text, "\"ch", 3).name, "ch,1.typ", "a path's comma is its own")
        compare(NavHelp.labelAt(text, text.indexOf("@fig") + 1), "fig:a")
        compare(NavHelp.labelAt(text, text.indexOf("name") + 1), "")
    }
    function test_latexs_tokens() {
        const text = "\\label{sec:a} See \\cref{fig:a, tab:b} \\cite[p.~2]{knuth} \\input{ch/one} \\begin{lemma} \\R"
        const label = token(text, "sec:a", 1, "latex")
        compare(label.kind, "label")
        compare(label.name, "sec:a")
        compare(label.start, 0, "from the command's backslash")
        const second = token(text, "tab:b", 2, "latex")
        compare(second.kind, "ref")
        compare(second.name, "tab:b", "the key of the list the cursor is on")
        compare(second.start, text.indexOf("\\cref"))
        compare(token(text, "fig:a", 1, "latex").name, "fig:a")
        compare(token(text, "knuth", 1, "latex").kind, "cite")
        compare(token(text, "ch/one", 1, "latex").name, "ch/one")
        compare(token(text, "lemma", 1, "latex").name, "lemma")
        compare(token(text, "\\R", 1, "latex").name, "\\R")
        compare(NavHelp.labelAt(text, text.indexOf("tab:b"), "latex"), "tab:b")
        compare(NavHelp.labelAt(text, text.indexOf("knuth"), "latex"), "", "a key is no label")
        compare(NavHelp.labelAt(text, text.indexOf("sec:a"), "typst"), "", "Typst's reading")
    }
}
