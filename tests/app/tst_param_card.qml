import QtQuick
import QtTest
import PeerType

// SY-07: in a call's parentheses in the source, a card of its parameters: the one the cursor is
// on in full, every name below (those in the call green); hovering a name shows it; Esc puts
// the card away until the cursor leaves the call.
AppCase {
    name: "ParamCard"

    readonly property string doc: "= Title\n\n#image(\"pic.png\", width: 50%, fit: \"contain\")\n\n"
        + "#text(font: \"DejaVu Sans\", size: 14pt)[Quiet]\n\n#let mine(x) = x\n#mine(1)\n\nPlain text.\n"

    function initTestCase() {
        openProject({ "main.typ": doc }, "main.typ", false, { "pic.png": "pixel.png" })
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        toSource()
    }
    function card() { return editor.paramCard }
    function shown() { return card().shownParam ? card().shownParam.name : null }
    function shows(name, message) { tryVerify(() => card().opened && shown() === name, 3000, (message || name) + ": " + shown()) }

    function test_the_card_shows_the_parameter_the_cursor_is_on() {
        place(at("50%") + 1)
        shows("width", "the card opens in the parentheses")
        compare(card().focused.call.name, "image")
        place(at("\"contain\"") + 2)
        shows("fit")
        verify(card().shownParam.options.indexOf("\"cover\"") >= 0, "its values")
        verify(card().shownParam.about.length > 10, card().shownParam.about)
        place(at("\"pic.png\"") + 2)
        shows("source", "a positional argument")
    }
    function test_between_arguments_it_shows_the_function() {
        place(after("width: 50%,"))
        tryVerify(() => card().opened && shown() === null, 3000, "between arguments: " + shown())
        compare(card().focused.current, "")
        verify(card().focused.call.summary.length > 0)
    }
    function test_the_names_in_the_call_are_marked() {
        place(at("14pt"))
        shows("size")
        const given = card().focused.given
        verify(given.indexOf("font") >= 0 && given.indexOf("size") >= 0, JSON.stringify(given))
        const content = card().focused.params.filter(p => p.positional).pop().name // Typst's name for it
        verify(given.indexOf(content) >= 0, "the content block is the " + content + ": " + JSON.stringify(given))
        verify(findChild(card().contentItem, "param:fill") !== null, "every name is in the cloud")
    }
    function test_hovering_a_name_shows_it() {
        place(at("14pt"))
        tryVerify(() => card().opened, 3000)
        const chip = findChild(card().contentItem, "param:fill")
        mouseMove(chip, chip.width / 2, chip.height / 2)
        shows("fill")
        mouseMove(editor, 5, 5)
        shows("size")
    }
    function test_outside_calls_and_in_the_documents_own_functions_there_is_none() {
        place(at("Plain text"))
        settle(200)
        verify(!card().opened, "plain text")
        place(at("1)"))
        settle(200)
        verify(!card().opened, "a function of the document's own")
        place(after("[Qui"))
        settle(200)
        verify(!card().opened, "inside a content block")
    }
    function test_escape_puts_it_away_until_the_cursor_leaves_the_call() {
        place(at("50%") + 1)
        tryVerify(() => card().opened, 3000)
        keyClick(Qt.Key_Escape)
        tryVerify(() => !card().opened, 2000)
        place(at("\"contain\"") + 2)
        settle(200)
        verify(!card().opened, "still away in the same call")
        place(at("14pt"))
        tryVerify(() => card().opened, 3000, "back in another call")
    }
}
