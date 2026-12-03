import QtQuick
import QtTest
import Typstuff

// SY-07: Ctrl+Space in a call's parentheses in the source, a card of its parameters: the one
// the cursor is on in full, every name below (those in the call green); hovering a name shows
// it; it follows the cursor from call to call; Ctrl+Space again, Esc or leaving the calls puts
// it away.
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
        card().dismiss() // each test asks for it afresh
    }
    function card() { return editor.paramCard }
    function shown() { return card().shownParam ? card().shownParam.name : null }
    function ask(position) {
        place(position)
        keyClick(Qt.Key_Space, Qt.ControlModifier)
    }
    function shows(name, message) { tryVerify(() => card().opened && shown() === name, 3000, (message || name) + ": " + shown()) }

    function test_only_on_ctrl_space_which_toggles_it() {
        place(at("50%") + 1)
        settle(300)
        verify(!card().opened, "not offered by just resting in a call")
        keyClick(Qt.Key_Space, Qt.ControlModifier)
        shows("width", "Ctrl+Space shows it")
        verify(!editor.completionPopup.visible, "in a call, the card rather than completions")
        keyClick(Qt.Key_Space, Qt.ControlModifier)
        tryVerify(() => !card().opened, 2000, "Ctrl+Space again puts it away")
        place(at("\"contain\"") + 2)
        settle(300)
        verify(!card().opened, "and it stays away")
    }
    function test_it_follows_the_cursor_until_it_leaves_the_calls() {
        ask(at("50%") + 1)
        shows("width")
        place(at("14pt"))
        shows("size", "into another call")
        place(at("Plain text"))
        tryVerify(() => !card().opened, 2000, "out of the calls")
        place(at("14pt"))
        settle(300)
        verify(!card().opened, "not back without asking")
    }
    function test_the_card_shows_the_parameter_the_cursor_is_on() {
        ask(at("50%") + 1)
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
        ask(after("width: 50%,"))
        tryVerify(() => card().opened && shown() === null, 3000, "between arguments: " + shown())
        compare(card().focused.current, "")
        verify(card().focused.call.summary.length > 0)
    }
    function test_the_names_in_the_call_are_marked() {
        ask(at("14pt"))
        shows("size")
        const given = card().focused.given
        verify(given.indexOf("font") >= 0 && given.indexOf("size") >= 0, JSON.stringify(given))
        const content = card().focused.params.filter(p => p.positional).pop().name // Typst's name for it
        verify(given.indexOf(content) >= 0, "the content block is the " + content + ": " + JSON.stringify(given))
        verify(findChild(card().contentItem, "param:fill") !== null, "every name is in the cloud")
    }
    function test_hovering_a_name_shows_it() {
        ask(at("14pt"))
        tryVerify(() => card().opened, 3000)
        const chip = findChild(card().contentItem, "param:fill")
        mouseMove(chip, chip.width / 2, chip.height / 2)
        shows("fill")
        mouseMove(editor, 5, 5)
        shows("size")
    }
    function test_outside_calls_and_in_the_documents_own_functions_there_is_none() {
        for (const [where, what] of [[at("Plain text"), "plain text"], [at("1)"), "a function of the document's own"],
                                     [after("[Qui"), "inside a content block"]]) {
            ask(where)
            settle(300)
            verify(!card().opened, what)
            keyClick(Qt.Key_Escape) // completions, if Ctrl+Space offered some
        }
    }
    function test_escape_puts_it_away() {
        ask(at("50%") + 1)
        tryVerify(() => card().opened, 3000)
        keyClick(Qt.Key_Escape)
        tryVerify(() => !card().opened, 2000)
        place(at("14pt"))
        settle(300)
        verify(!card().opened, "still away in another call")
        keyClick(Qt.Key_Space, Qt.ControlModifier)
        shows("size", "until asked again")
    }
}
