import QtQuick
import QtTest
import Typstuff
import "../../src/ui/qml/Cards.js" as Cards
import "../../src/ui/qml/Tables.js" as Tables

// WG-01…WG-11: the cards that open on the pages at the cursor, and editing through them.
AppCase {
    name: "PageCards"

    readonly property string doc: "#set heading(numbering: \"1.\")\n= Intro <intro>\n\n"
        + "#block(width: 50%, fill: red)[Boxed words here.]\n\n"
        + "See @intro and @knuth for more.\n\n"
        + "Note#footnote[The note text.] after.\n\n"
        + "#table(\n  columns: 2,\n  [A1], [B1],\n  [A2], [B2],\n)\n\n"
        + "#figure(image(\"pic.png\", width: 40%), caption: [A pic]) <fig>\n\n"
        + "#v(2em)\n\nAfter space.\n\n"
        + "#let made = [Generated words]\n#made\n\n"
        + "#figure(table(columns: 2, [T1], [T2]), caption: [Table cap]) <tab>\n\n"
        + "== Second\n\n#bibliography(\"refs.bib\")\n"
    readonly property string bib: "@book{knuth, title={The Art of Programming}, author={Knuth, Donald}, year={1968}}\n"
        + "@article{lamport, title={LaTeX Notes}, author={Lamport, Leslie}, year={1986}}\n"
    readonly property var cards: preview ? preview.pageCards : null

    function initTestCase() {
        openProject({ "main.typ": doc, "refs.bib": bib }, "main.typ", false, { "pic.png": "pixel.png" })
        verify(Workspace.errorCount === 0, JSON.stringify(Workspace.diagnostics))
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/) // a card must never see another card's place
        setText(doc, 0)
        place(at("After space"))
        toPage()
    }
    function cardAt(position) {
        place(position)
        settle(100)
        return cards.isOpen ? cards.kind : ""
    }

    function test_which_card_data() {
        return [
            { tag: "inspector in a block", needle: "Boxed", offset: 2, kind: "inspector" },
            { tag: "reference", needle: "@intro", offset: 2, kind: "ref" },
            { tag: "citation", needle: "@knuth", offset: 2, kind: "cite" },
            { tag: "footnote", needle: "note text", offset: 2, kind: "footnote" },
            { tag: "table cell", needle: "A1", offset: 1, kind: "table" },
            { tag: "figure caption", needle: "A pic", offset: 1, kind: "figure" },
            { tag: "heading", needle: "Intro", offset: 2, kind: "label" },
            { tag: "text made by a let", needle: "Generated words", offset: 2, kind: "generated" },
            { tag: "plain text", needle: "After space", offset: 2, kind: "" },
            { tag: "text after a footnote", needle: "after.", offset: 2, kind: "" },
            { tag: "file start", needle: "#set", offset: 0, kind: "" },
        ]
    }
    function test_which_card(data) {
        compare(cardAt(at(data.needle, data.offset)), data.kind)
    }
    // Esc in a footnote's text on the pages: back to the text after its mark.
    function test_escape_leaves_a_footnote() {
        place(at("The note text", 4))
        press(Qt.Key_Escape)
        compare(cursor(), after("The note text.]"), "after the footnote")
        typeRaw("Z")
        verify(text().indexOf("Note#footnote[The note text.]Z after.") >= 0, JSON.stringify(text()))
    }
    // Tab and Shift+Tab on the pages go from cell to cell, the text selected; Tab in the last
    // cell adds a row, the cursor in its first cell.
    function test_tab_goes_through_the_cells() {
        place(at("A1", 1))
        press(Qt.Key_Tab)
        compare(editor.textRange(editor.selectionStart, editor.selectionEnd), "B1", "the next cell, selected")
        typeRaw("X")
        verify(text().indexOf("[A1], [X],") >= 0, JSON.stringify(text()))
        press(Qt.Key_Tab, Qt.ShiftModifier)
        compare(editor.textRange(editor.selectionStart, editor.selectionEnd), "A1", "back")
        place(at("B2", 1))
        press(Qt.Key_Tab)
        tryVerify(() => /\[B2\],\n\s*\[\], \[\],/.test(text()), 3000, "a new row: " + JSON.stringify(text()))
        typeRaw("N")
        verify(/\[B2\],\n\s*\[N\], \[\],/.test(text()), "typed into its first cell: " + JSON.stringify(text()))
        verify(text().indexOf("\t") < 0, "no tab characters")
    }
    function test_no_card_on_the_source_side() {
        toSource()
        compare(cardAt(at("Boxed", 2)), "")
    }
    function test_no_card_with_a_selection() {
        place(at("Boxed", 2))
        verify(cards.isOpen)
        editor.select(at("Boxed"), after("Boxed"))
        settle(50)
        verify(!cards.isOpen)
    }
    // The cards sit under the cursor's line; the inspector under the whole call.
    function test_card_placement() {
        place(at("Boxed", 2))
        const c = myCaret()
        compare(cards.page, c.page)
        const call = cards.call
        const areas = Workspace.carets.areasOf("main.typ", call.range.start, call.range.end)
        const bottom = Math.max(...areas.filter(a => a.page === c.page).map(a => a.y + a.height))
        verify(cards.topPt >= bottom - 0.5, "under the block: " + cards.topPt + " vs " + bottom)
        place(at("@intro", 2))
        verify(Math.abs(cards.topPt - (myCaret().top + myCaret().height)) < 0.5, "under the line")
    }

    // WG-01: changing an argument through the inspector's edit.
    function test_inspector_edits_an_argument() {
        place(at("Boxed", 2))
        compare(cards.call.name, "block")
        const edit = Cards.setArg(cards.call, "width", "70%", (a, b) => editor.textRange(a, b))
        cards.applyEdit(edit)
        settle()
        verify(text().indexOf("#block(width: 70%, fill: red)") >= 0, JSON.stringify(text().slice(30, 80)))
        verify(cards.isOpen, "still open")
    }
    // WG-02: markers for calls that draw nothing; clicking one puts the cursor in the call.
    function test_spacer_markers() {
        const markers = preview.pageCards.markers
        tryVerify(() => markers.places.length > 0, 3000, "a marker for #v")
        const m = markers.places[0]
        compare(text().slice(m.start, m.start + 3), "#v(")
        verify(m.x <= 4, "at the page's edge, clear of the text even with narrow margins: " + m.x)
        clickPagePoint(m.page, m.x + 4, m.y + 4)
        cursorIs(m.start + 1, "the cursor goes into the call")
        compare(cards.kind, "inspector")
        compare(cards.call.name, "v")
    }
    // WG-03
    function test_table_strip_inserts_a_row() {
        place(at("A1", 1))
        compare(cards.kind, "table")
        cards.cardContent.run((m, c) => Tables.insertRow(m, c, true))
        settle()
        verify(/\[A1\], \[B1\],\s*\[\], \[\],\s*\[A2\]/.test(text()), JSON.stringify(text().slice(at("#table"), at("#table") + 70)))
    }
    function test_table_strip_deletes_a_column() {
        place(at("B2", 1))
        cards.cardContent.run((m, c) => Tables.deleteColumn(m, c))
        settle()
        verify(text().indexOf("[B1]") < 0 && text().indexOf("[A1]") >= 0, JSON.stringify(text().slice(at("#table"), at("#table") + 60)))
    }
    // WG-12: the table tools are icon buttons in groups, each tip above it (clear of the others).
    function test_table_tools_are_grouped_icons_with_tips_above() {
        place(at("A1", 1))
        compare(cards.kind, "table")
        const below = findChild(cards.cardContent, "tableTool:rowBelow")
        verify(below && below.enabled, "the row-below tool")
        const tips = ["rowAbove", "rowBelow", "rowDelete", "colLeft", "colRight", "colDelete", "mergeRight", "mergeDown", "split", "header"]
        for (const name of tips)
            verify(findChild(cards.cardContent, "tableTool:" + name) !== null, name)
        verify(!findChild(cards.cardContent, "tableTool:split").enabled, "nothing merged: no split")
        mouseMove(below, below.width / 2, below.height / 2)
        const tip = findChild(below, "tableToolTip")
        tryVerify(() => tip.visible, 3000, "its tip")
        compare(tip.text, "Insert a row below")
        verify(tip.y + tip.height <= 0, "above the button: " + tip.y)
        mouseClick(below)
        settle()
        verify(/\[A1\], \[B1\],\s*\[\], \[\],\s*\[A2\]/.test(text()), JSON.stringify(text().slice(at("#table"), at("#table") + 70)))
    }
    // WG-13: a marker's tip shows beside it, at its height (not under it, over the lines below).
    function test_a_markers_tip_is_beside_it() {
        const markers = preview.pageCards.markers
        tryVerify(() => markers.places.length > 0, 3000)
        const m = markers.places[0]
        tryVerify(() => findChild(preview, "spacerMarker") !== null, 3000, "the marker is drawn")
        const marker = findChild(preview, "spacerMarker")
        const tip = findChild(marker, "markerTip")
        const p = pagePoint(m.page, m.x + 4, m.y + 4)
        mouseMove(preview.pageMouseArea, p.x, p.y)
        tryVerify(() => tip.visible, 3000, "the tip shows")
        verify(tip.x >= marker.width, "to the right of the marker: " + tip.x)
        verify(Math.abs(tip.y + tip.height / 2 - marker.height / 2) < 2, "at its height: " + tip.y)
        mouseMove(preview, 5, 5)
    }
    // WG-04
    function test_reference_card_renames_and_goes_to() {
        place(at("@intro", 2))
        compare(cards.kind, "ref")
        const card = cards.cardContent
        verify(card.target !== null, "the label is known")
        card.rename("fig")
        settle()
        verify(text().indexOf("See @fig and") >= 0, "the reference points elsewhere")
    }
    // WG-05
    function test_citation_card_knows_the_entry() {
        place(at("@knuth", 2))
        compare(cards.kind, "cite")
        const card = cards.cardContent
        verify(card.entry !== null, "the .bib entry is found")
        compare(card.entry.title, "The Art of Programming")
        card.setKey("lamport")
        settle()
        verify(text().indexOf("@lamport for more") >= 0, JSON.stringify(text().slice(at("See"), at("See") + 40)))
    }
    // The entry stays found while the document compiles again (typing elsewhere): the card does
    // not say "No entry" in between.
    function test_citation_card_keeps_the_entry_through_compiles() {
        place(at("@knuth", 2))
        compare(cards.kind, "cite")
        verify(cards.cardContent.entry !== null)
        Workspace.compiled() // as after any edit
        verify(cards.cardContent.entry !== null, "still found after a compile")
    }
    // WG-06: renaming a label updates every reference.
    function test_label_chip_renames_everywhere() {
        place(at("Intro", 2))
        compare(cards.kind, "label")
        const field = findChild(cards.cardContent, "labelField")
        verify(field !== null)
        compare(field.text, "intro")
        field.forceActiveFocus()
        field.selectAll()
        typeRaw("start")
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("= Intro <start>") >= 0, "the label")
        verify(text().indexOf("See @start and") >= 0, "the reference")
        compare(win.cursorSide, "page")
    }
    function test_label_chip_adds_a_label() {
        place(at("Second", 2))
        compare(cards.kind, "label")
        const field = findChild(cards.cardContent, "labelField")
        compare(field.text, "")
        field.forceActiveFocus()
        typeRaw("sec2")
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("== Second <sec2>") >= 0, JSON.stringify(text().slice(at("== Second"), at("== Second") + 20)))
    }
    // WG-07
    function test_figure_card_sets_the_width() {
        place(at("A pic", 1))
        compare(cards.kind, "figure")
        const card = cards.cardContent
        verify(card.image !== null)
        compare(card.widthValue.number, 40)
        card.setArg(card.image, "width", "60%")
        settle()
        verify(text().indexOf("image(\"pic.png\", width: 60%)") >= 0, JSON.stringify(text().slice(at("#figure"), at("#figure") + 50)))
    }
    // WG-08
    function test_footnote_card_edits_the_note() {
        place(at("note text", 2))
        compare(cards.kind, "footnote")
        const field = findChild(cards.cardContent, "footnoteField")
        compare(field.text, "The note text.")
        field.forceActiveFocus()
        field.selectAll()
        typeRaw("New note.")
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("#footnote[New note.]") >= 0, JSON.stringify(text().slice(at("Note"), at("Note") + 30)))
        verify(!field.activeFocus, "the keyboard goes back")
    }
    // WG-09
    function test_style_panel_lists_and_adds_rules() {
        win.showPanel("style")
        const panel = win.sidePanelItem.stylePanel
        tryVerify(() => panel.rules.length === 1, 2000, "the set rule is listed")
        compare(panel.rules[0].name, "heading")
        panel.addRule("text")
        settle()
        verify(text().indexOf("#set heading(numbering: \"1.\")\n#set text()") >= 0, JSON.stringify(text().slice(0, 60)))
        compare(panel.rules.length, 2)
        win.showPanel("files")
    }
    // WG-09: a size's number shows whole in the panel at its narrowest, the name giving way.
    function test_style_panel_size_fields_show_their_number() {
        const width = Workspace.settings.sidePanelWidth
        Workspace.settings.sidePanelWidth = 200
        editor.replaceRange(0, 0, "#set text(size: 22.5pt)\n")
        win.showPanel("style")
        const panel = win.sidePanelItem.stylePanel
        tryVerify(() => panel.rules.some(r => r.name === "text"), 2000)
        let field = null
        tryVerify(() => (field = findChild(panel, "lengthNumber")) !== null && field.visible && field.width > 0, 3000, "the size's field")
        verify(field.contentWidth <= field.width - field.leftPadding - field.rightPadding,
               "22.5 fits: " + field.contentWidth + " in " + field.width)
        compare(field.text, "22.5")
        win.showPanel("files")
        Workspace.settings.sidePanelWidth = width
    }
    // WG-10: Ctrl+Enter from generated text goes to the source.
    function test_generated_card_to_source() {
        place(at("Generated words", 2))
        compare(cards.kind, "generated")
        cards.toSource()
        settle(100)
        compare(win.cursorSide, "source")
    }
    // The cards follow the text: an edit elsewhere keeps the card on the same construct.
    function test_card_follows_edits_before_it() {
        place(at("note text", 2))
        compare(cards.kind, "footnote")
        editor.replaceRange(0, 0, "// comment\n")
        settle()
        compare(cards.kind, "footnote")
        compare(findChild(cards.cardContent, "footnoteField").text, "The note text.")
    }
    // Moving between places that call for different cards: each card only ever sees its own.
    function test_card_changes_cleanly() {
        const places = [at("T1", 1), at("Table cap", 2), at("A1", 1), at("A pic", 1), at("note text", 2),
                        at("@intro", 2), at("Boxed", 2), at("T2", 1), at("Intro", 2), at("@knuth", 2), at("T1", 1)]
        for (const p of places)
            place(p)
        compare(cards.kind, "table")
    }

    // WG-08: a long note wraps in the field, which grows to a few lines and no more.
    function test_footnote_field_wraps() {
        place(at("note text", 2))
        const field = findChild(cards.cardContent, "footnoteField")
        const one = field.height
        const long = "A long note " + "that goes on and on ".repeat(12) + "to its end."
        editor.replaceRange(at("The note text."), after("The note text."), long)
        settle()
        place(at("A long note", 2))
        tryCompare(findChild(cards.cardContent, "footnoteField"), "text", long)
        const grown = findChild(cards.cardContent, "footnoteField")
        verify(grown.height > one * 1.5, "taller for a long note: " + grown.height + " vs " + one)
        verify(grown.height <= grown.maxLines * grown.lineHeight + 12, "at most a few lines: " + grown.height)
    }

    // WG-11: a citation, reference or footnote mark under the mouse is underlined; a click on it
    // with the cursor already there opens its card.
    function markBox(start, end) {
        const a = caretOf(start)
        const b = caretOf(end)
        return { page: a.page, x: (a.x + b.x) / 2, y: a.top + a.height / 2 }
    }
    function hoverMark(box) {
        const p = pagePoint(box.page, box.x, box.y)
        mouseMove(preview.pageMouseArea, p.x, p.y)
        tryVerify(() => preview.pageHover.cards.hovered !== null && preview.pageHover.cards.hovered.page === box.page
                  && Math.abs(preview.pageHover.cards.hovered.x + preview.pageHover.cards.hovered.width / 2 - box.x) < 1,
                  2000, "the mark is underlined")
        return p
    }
    function test_marks_open_their_cards_data() {
        return [
            { tag: "citation", needle: "@knuth", length: 6, kind: "cite" },
            { tag: "reference", needle: "@intro", length: 6, kind: "ref" },
            { tag: "footnote", needle: "#footnote[The note text.]", length: 25, kind: "footnote" },
        ]
    }
    function test_marks_open_their_cards(data) {
        const start = at(data.needle)
        const p = hoverMark(markBox(start, start + data.length))
        verify(findChild(preview.pageHover, "cardMark").visible)
        mouseClick(preview.pageMouseArea, p.x, p.y)
        settle(150)
        verify(cursor() >= start - 1 && cursor() <= start + data.length, "the first click puts the cursor there: " + cursor())
        wait(Qt.styleHints.mouseDoubleClickInterval + 50) // a second click, not a double click
        mouseMove(preview.pageMouseArea, p.x + 1, p.y)
        tryVerify(() => preview.pageHover.cards.hovered !== null, 2000)
        mouseClick(preview.pageMouseArea, p.x + 1, p.y)
        settle(150)
        tryCompare(cards, "kind", data.kind)
    }
    function test_plain_text_has_no_mark() {
        const c = caretOf(at("After space", 3))
        const p = pagePoint(c.page, c.x, c.top + c.height / 2)
        mouseMove(preview.pageMouseArea, p.x, p.y)
        settle(200)
        compare(preview.pageHover.cards.hovered, null)
    }
}
