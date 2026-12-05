import QtQuick
import QtTest
import "../../src/ui/qml/ErrorHelp.js" as ErrorHelp

// What the cards add to Typst's words: how to get a plain character, what to do about a font.
TestCase {
    name: "ErrorHelp"

    function test_a_missing_font_says_what_to_do() {
        const h = ErrorHelp.hints({ message: "unknown font family: fira sans", hints: "" })
        verify(h.indexOf("install it") >= 0 && h.indexOf("Document style") >= 0, h)
    }
    function test_typsts_own_hint_comes_first() {
        const h = ErrorHelp.hints({ message: "unclosed label", hints: "hint: labels end with >" })
        compare(h.split("\n")[0], "labels end with >")
        verify(h.indexOf("\\<") > 0, h)
    }
    function test_typsts_advice_is_for_typst_documents() {
        const d = { message: "unclosed label", hints: "hint: labels end with >" }
        compare(ErrorHelp.hints(d, "latex"), "labels end with >", "the engine's own hint only")
        verify(ErrorHelp.hints(d, "typst").indexOf("\\<") > 0)
    }
    function test_nothing_to_add() {
        compare(ErrorHelp.hints({ message: "expected expression", hints: "" }), "")
        compare(ErrorHelp.hints({}), "")
        compare(ErrorHelp.message({ message: "unknown font family: x" }), "Unknown font family: x")
    }
}
