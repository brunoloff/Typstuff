import QtQuick
import QtTest
import Typstuff

// The small explanations: why the toolbar is greyed, what the dot by a file is, which style
// rule applies, where a deck's text size is set, and the parameter card beside the code.
AppCase {
    name: "Hints"

    readonly property string doc: "#set par(justify: true)\n#set text(size: 11pt)\n#set par(justify: false)\n\n= Title\n\n"
        + "#v(0.1cm)\nSome text $x + y$ here.\n\n#block[\n  #set text(size: 20pt)\n  Big.\n]\n\n"
        + "#text(size: 12pt)[a]\nShort.\n"

    function initTestCase() { openProject({ "main.typ": doc, "other.typ": "= Other\n" }, "main.typ") }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        toSource()
    }

    // FM-17: a disabled toolbar button says why it is greyed: in code, in math.
    function test_greyed_buttons_say_why() {
        const greyed = findChild(win.contentItem, "greyedTip") // the main window's (the pages' window has one too)
        place(at("#v(0.1cm)") + 3)
        tryVerify(() => findChild(win.contentItem, "formatBar").greyedBecause.indexOf("in code") >= 0, 3000)
        const buttons = greyed.row
        let target = null
        for (const child of buttons.children)
            if (child.tip !== undefined && child.tip.indexOf("Bold") === 0)
                target = child
        verify(target && !target.enabled, "Bold is greyed in code")
        mouseMove(target, target.width / 2, target.height / 2)
        tryVerify(() => greyed.tipItem.visible, 3000, "the tip shows over a greyed button")
        compare(greyed.tipItem.text, "Bold: formatting is for text; the cursor is in code")
        place(at("x + y") + 1)
        tryVerify(() => greyed.tipItem.text === "Bold: not available inside math", 3000, greyed.tipItem.text)
        place(at("Short."))
        tryVerify(() => !greyed.tipItem.visible && target.enabled, 3000, "in text: no tip, the button works")
        mouseMove(win.contentItem, 5, 300)
    }
    // PR-28: the dot by the main file says what it is.
    function test_the_main_files_dot_explains_itself() {
        win.showPanel("files")
        const dot = findChild(win.sidePanelItem, "mainFileDot")
        tryVerify(() => dot && dot.visible, 3000)
        mouseMove(dot, dot.width / 2, dot.height / 2)
        const tip = findChild(dot, "mainFileTip")
        tryVerify(() => tip.visible, 3000, "the dot's tip")
        verify(tip.text.indexOf("main file") >= 0, tip.text)
        mouseMove(win.contentItem, 5, 300)
    }
    // WG-14: the Style panel groups rules by where they apply and marks those overridden.
    function test_the_style_panel_says_which_rule_applies() {
        win.showPanel("style")
        const panel = win.sidePanelItem.stylePanel
        tryVerify(() => panel.groups.length === 2, 3000, JSON.stringify(panel.groups.map(g => g.label)))
        compare(panel.groups[0].label, "Whole document, from each rule on")
        verify(panel.groups[1].label.indexOf("Inside #block") === 0, panel.groups[1].label)
        const first = panel.groups[0].entries[0]
        compare(first.rule.name, "par")
        verify(first.overridden, "the first par rule is overridden by the later one")
        const notes = []
        const walk = item => { for (const c of item.children) { if (c.objectName === "overriddenNote" && c.visible) notes.push(c.text); walk(c) } }
        walk(panel)
        compare(notes.length, 1, JSON.stringify(notes))
        verify(notes[0].indexOf("line 3") >= 0, notes[0])
        verify(!findChild(panel, "deckSizeHint").visible, "an article: no hint about slides")
        win.showPanel("files")
    }
    // WG-15: in a typslides deck, where the body text's size is set. (The import is read, not
    // compiled: in raw text here, so that no package is fetched.)
    function test_a_deck_says_where_its_text_size_is() {
        setText("```\n#import \"@preview/typslides:1.2.6\": *\n```\n" + doc, 0)
        win.showPanel("style")
        const hint = findChild(win.sidePanelItem.stylePanel, "deckSizeHint")
        tryVerify(() => hint.visible, 3000)
        verify(hint.text.indexOf("font-size") >= 0, hint.text)
        win.showPanel("files")
        setText(doc, 0)
    }
    // SY-10: the parameter card beside the line when the lines leave it room, else under it.
    function test_the_parameter_card_goes_beside_the_code() {
        const card = editor.paramCard
        place(at("12pt") + 1)
        keyClick(Qt.Key_Space, Qt.ControlModifier)
        tryVerify(() => card.opened, 3000)
        verify(card.at.beside, "short lines: beside")
        const lineEnd = editor.textArea.positionToRectangle(after("#text(size: 12pt)[a]"))
        verify(card.x > lineEnd.x, "to the right of the line: " + card.x + " vs " + lineEnd.x)
        keyClick(Qt.Key_Space, Qt.ControlModifier)
        tryVerify(() => !card.opened, 2000)
    }
}
