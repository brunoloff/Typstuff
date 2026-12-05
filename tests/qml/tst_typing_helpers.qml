import QtQuick
import QtTest
import "../../src/ui/qml/Snippets.js" as Snippets
import "../../src/ui/qml/CompletionTriggers.js" as CompletionTriggers
import "../../src/ui/qml/ClickPlaces.js" as ClickPlaces
import "../../src/ui/qml/PaletteCommands.js" as PaletteCommands
import "../../src/ui/qml/Shortcuts.js" as Shortcuts

// The small rules behind typing and finding: the order of an insert's places, what "#" and "@"
// ask of the completions, where a click by an equation puts the cursor, the palette's order
// and the list of keyboard shortcuts.
TestCase {
    name: "TypingHelpers"

    // Places numbered "${2:words}" are visited first, by number; the others in the text's order.
    function test_places_in_their_order() {
        compare(Snippets.parse("a${}b${}c"), { text: "abc", cursor: 1, stops: [{ start: 2, end: 2 }] })
        const p = Snippets.parse("#f(n: ${2:none})[${1:}]${}")
        compare(p.text, "#f(n: none)[]")
        compare(p.cursor, 12, "the statement first")
        compare(p.stops, [{ start: 6, end: 10 }, { start: 13, end: 13 }])
        compare(Snippets.parse("${1}x"), { text: "1x", cursor: 0 }, "a place's words may be a number")
        compare(Snippets.parse("plain"), { text: "plain", cursor: 5 })
    }

    // "#" anywhere; "@" at a word's start in markup only.
    function test_what_asks_for_completions() {
        compare(CompletionTriggers.asked("a#", "markup"), "#")
        compare(CompletionTriggers.asked(" @", "markup"), "@")
        compare(CompletionTriggers.asked("@", "markup"), "@", "at the text's start")
        compare(CompletionTriggers.asked("(@", "markup"), "@")
        compare(CompletionTriggers.asked("a@", "markup"), "", "an address")
        compare(CompletionTriggers.asked("\\@", "markup"), "", "escaped")
        compare(CompletionTriggers.asked(" @", "math"), "", "in math")
        compare(CompletionTriggers.asked(" @", "code"), "")
        compare(CompletionTriggers.asked(" @", "raw"), "")
        compare(CompletionTriggers.asked("ab", "markup"), "")
    }
    function test_only_the_languages_triggers_ask() {
        compare(CompletionTriggers.asked("a#", "markup", "@"), "", "not one of the language's")
        compare(CompletionTriggers.asked(" @", "markup", "@"), "@")
        compare(CompletionTriggers.asked("", "markup", "#@"), "", "nothing typed")
    }
    function test_what_narrows_the_list() {
        verify(CompletionTriggers.goesOn("eq:bin", false, true), "a label's colon")
        verify(!CompletionTriggers.goesOn("eq:bin", false, false), "not a name's")
        verify(CompletionTriggers.goesOn("text", false, false))
        verify(!CompletionTriggers.goesOn("a b", false, true))
        verify(CompletionTriggers.goesOn("\"New Comp", true, false), "a string's words")
        verify(!CompletionTriggers.goesOn(null, false, false))
        verify(CompletionTriggers.goesOn("\\fr", false, false), "LaTeX's command, with its backslash")
        verify(!CompletionTriggers.goesOn("\\fr\\", false, false))
        verify(CompletionTriggers.goesOn("ch/one", false, true), "a path in braces")
    }
    function test_latexs_triggers() {
        const latex = "\\{,"
        compare(CompletionTriggers.asked(" \\", "markup", latex), "\\")
        compare(CompletionTriggers.asked("\\\\", "markup", latex), "", "a line break")
        compare(CompletionTriggers.asked("f{", "markup", latex), "{")
        compare(CompletionTriggers.asked("{}", "markup", latex), "{}", "typed with its closer")
        compare(CompletionTriggers.asked("{}", "markup"), "", "not Typst's")
        compare(CompletionTriggers.asked("a,", "markup", latex), ",")
        compare(CompletionTriggers.asked(" @", "markup", latex), "", "no reference's @")
        compare(CompletionTriggers.asked(" {", "markup"), "", "not Typst's")
    }

    // A click by an equation (equations [start, end) of a fake compile, each with its box).
    readonly property var carets: ({
        list: [{ start: 10, end: 30, block: true, page: 0, x: 100, y: 50, width: 80, height: 20 },
               { start: 40, end: 45, block: false, page: 0, x: 20, y: 90, width: 10, height: 8 }],
        equationAt(path, p) {
            const e = this.list.find(e => p >= e.start && p < e.end)
            return e ? { start: e.start, end: e.end, block: e.block } : {}
        },
        areasOf(path, from, to) { return this.list.filter(e => e.start === from).map(e => ({ page: e.page, x: e.x, y: e.y, width: e.width, height: e.height })) }
    })
    function test_where_a_click_by_an_equation_goes() {
        compare(ClickPlaces.target(carets, "m", 30, true, { page: 0, x: 181, y: 60 }), 29,
                "at a display equation's right edge (the place after its $): inside it")
        compare(ClickPlaces.target(carets, "m", 20, true, { page: 0, x: 150, y: 60 }), 20, "on it: where it was")
        compare(ClickPlaces.target(carets, "m", 20, false, { page: 0, x: 400, y: 60 }), 30, "beside it: after it")
        compare(ClickPlaces.target(carets, "m", 20, false, { page: 1, x: 150, y: 60 }), 30, "another page's click")
        compare(ClickPlaces.target(carets, "m", 42, false, { page: 0, x: 25, y: 94 }), 45, "inline math beside: after it")
        compare(ClickPlaces.target(carets, "m", 42, true, { page: 0, x: 25, y: 94 }), 42, "inline math on it: there")
        compare(ClickPlaces.target(carets, "m", 5, true, null), 5, "no equation")
    }

    // The inserts first when the query names one by a word's start.
    function test_the_palettes_order() {
        const places = [{ group: "Headings", text: "Proof of it" }]
        const inserts = [{ group: "Insert", text: "Proof" }, { group: "Insert", text: "Numbered equation, with a label" }]
        const commands = [{ group: "Commands", text: "Zoom in" }]
        compare(PaletteCommands.ranked("proof", places, inserts.slice(0, 1), commands)[0].group, "Insert")
        compare(PaletteCommands.ranked("equat", places, inserts.slice(1), commands)[0].group, "Insert", "a word's start")
        compare(PaletteCommands.ranked("of", places, [], commands)[0].group, "Headings")
        compare(PaletteCommands.ranked("roof", places, inserts.slice(0, 1), commands)[0].group, "Headings", "not inside a word")
        compare(PaletteCommands.ranked("", places, inserts, commands)[0].group, "Headings")
    }

    // The menus' keys, then the palette's that no menu has, the toolbar's and the text's.
    function test_the_shortcuts_list() {
        const rows = Shortcuts.rows([{ title: "Edit", rows: [{ text: "Undo", keys: "Ctrl+Z" }, { text: "Go to…", keys: "Ctrl+K" }] },
                                     { title: "File", rows: [{ text: "No keys", keys: "" }, { text: "Save and push", keys: "Ctrl+S" }] }])
        compare(rows[0], { group: "Edit", text: "Undo", keys: "Ctrl+Z" })
        verify(!rows.some(r => r.text === "No keys"), "only rows with keys")
        verify(!rows.some(r => r.group === "Commands" && r.keys === "Ctrl+S"), "the palette's Save once, in its menu")
        verify(rows.some(r => r.group === "Commands" && r.keys === "Ctrl+Shift+H"), "the palette's own")
        verify(rows.some(r => r.group === "Formatting" && r.text === "Bold"))
        verify(rows.some(r => r.group === "In the text" && r.keys === "Ctrl+Space"))
    }
}
