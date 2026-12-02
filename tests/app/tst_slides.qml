import QtQuick
import QtTest
import PeerType

// A deck's slides as wholes: the commands on the slide at the cursor (palette, dock, Insert), the
// outline's menu and drag, the counter's slide and step, Ctrl+PgDown past the steps, the steps'
// markers on the pages, "Reveal from step" in the dock and the footnote hint on animated slides.
// The deck defines its own slide (a page per step) so that it needs no package.
AppCase {
    name: "Slides"

    readonly property string doc: "#set page(width: 16cm, height: 9cm)\n"
        + "#let slide(title: none, steps: 1, body) = for k in range(1, steps + 1) [#pagebreak(weak: true)\n== #title\n\n#body]\n"
        + "#let pause = []\n#let uncover(spec, body) = body\n\n"
        + "#slide(title: [One])[\n- First point here.#footnote[Plain note.]\n- Second point.\n]\n\n"
        + "#slide(title: [Two], steps: 3)[\n- Third point.#footnote[Step note.]\n#pause\n- Fourth point.\n#uncover(\"3-\")[- Fifth point.]\n]\n\n"
        + "#slide(title: [Three])[\nClosing words.\n]\n"

    function initTestCase() {
        openProject({ "main.typ": doc }, "main.typ")
        tryVerify(() => preview.pageList.count === 5, 10000, "a page for each step: " + preview.pageList.count)
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        setText(doc, 0)
        toSource()
        tryVerify(() => slideMap().slides.length === 3, 3000, "the slides found on the pages")
    }
    function cleanup() { Workspace.settings.singlePage = false }
    function slideMap() { return preview.pageDock.slideMap }
    function titles() { return text().split("\n").filter(l => l.startsWith("#slide(")).map(l => /\[(\w+)\]/.exec(l)[1]) }

    // SL-01
    function test_move_duplicate_and_delete_are_one_step_each_data() {
        return [
            { tag: "down", action: "slide-down", titles: ["One", "Three", "Two"] },
            { tag: "up", action: "slide-up", titles: ["Two", "One", "Three"] },
            { tag: "duplicate", action: "slide-duplicate", titles: ["One", "Two", "Two", "Three"] },
            { tag: "delete", action: "slide-delete", titles: ["One", "Three"] },
        ]
    }
    function test_move_duplicate_and_delete_are_one_step_each(data) {
        place(at("Third point", 3))
        win.menuAction(data.action)
        compare(titles(), data.titles)
        if (data.action !== "slide-delete")
            compare(text().slice(cursor(), cursor() + 8), "rd point", "the cursor stays in the slide")
        editor.undo()
        compare(text(), doc, "one step to undo")
    }
    function test_select_a_slide() {
        place(at("Fourth", 2))
        win.menuAction("slide-select")
        verify(editor.selectedText.startsWith("#slide(title: [Two]"), editor.selectedText)
        verify(editor.selectedText.replace(/\u2029/g, "\n").endsWith("Fifth point.]\n]"), JSON.stringify(editor.selectedText))
    }
    function test_outside_a_slide_nothing_changes() {
        place(at("#let pause"))
        win.menuAction("slide-delete")
        compare(text(), doc)
    }
    function test_palette_lists_the_slide_commands() {
        win.paletteItem.open()
        verify(win.paletteItem.results.some(r => r.action === "slide-duplicate"))
        verify(win.paletteItem.results.some(r => r.action === "slide-new-steps" && r.group === "Insert"))
        win.paletteItem.close()
    }
    function test_new_slide_with_steps_goes_after_the_slide() {
        place(at("First point"))
        win.menuAction("slide-new-steps")
        verify(text().indexOf("Second point.\n]\n\n#slide(title: [])[\n- First point\n#pause") >= 0, JSON.stringify(text()))
        compare(text().slice(cursor() - "#slide(title: [".length, cursor() + 2), "#slide(title: [])", "the cursor in its title")
    }

    // SL-02
    function test_outline_menu_moves_a_slide() {
        const outline = win.sidePanelItem.outlinePanel
        tryVerify(() => Workspace.outline.some(e => e.text === "Three" && e.slide), 5000, JSON.stringify(Workspace.outline))
        const three = Workspace.outline.find(e => e.text === "Three")
        verify(outline.slideMenu.isSlide(three))
        outline.slideMenu.runOn(three, "slide-up")
        compare(titles(), ["One", "Three", "Two"])
        verify(!outline.slideMenu.isSlide(Workspace.outline.find(e => e.kind === "label") ?? { kind: "label" }))
    }
    function test_outline_drag_moves_a_slide() {
        win.showPanel("outline")
        const rows = findChild(win.sidePanelItem.outlinePanel, "outlineRows")
        tryVerify(() => rows.count > 0 && rows.model.some(e => e.slide), 5000)
        const from = rows.model.findIndex(e => e.slide)
        const first = rows.itemAtIndex(from)
        const end = (rows.count - from) * 27 + 10 // past the last row
        mousePress(first, 20, 13)
        for (let y = 13; y <= end; y += 6)
            mouseMove(first, 20, y)
        mouseRelease(first, 20, end)
        settle()
        compare(titles(), ["Two", "Three", "One"], "dragged past the last row")
    }

    // SL-03
    function test_counter_shows_slide_and_step() {
        Workspace.settings.singlePage = true
        settle()
        preview.showPage(2)
        tryCompare(findChild(win, "pageCounter"), "text", "Slide 2 of 3 · step 2 of 3", 3000)
        preview.showPage(4)
        tryCompare(findChild(win, "pageCounter"), "text", "Slide 3 of 3", 3000)
    }
    function test_next_slide_skips_the_steps() {
        Workspace.settings.singlePage = true
        settle()
        preview.showPage(1)
        win.menuAction("slide-next")
        tryCompare(preview, "shownPage", 4, 3000)
        win.menuAction("slide-previous")
        tryCompare(preview, "shownPage", 1, 3000)
        toPage()
        place(at("Third point"))
        tryVerify(() => [1, 2, 3].includes(preview.shownPage), 3000, "on slide Two")
        keyClick(Qt.Key_PageDown, Qt.ControlModifier)
        tryCompare(preview, "shownPage", 4, 3000, "Ctrl+PgDown on the pages")
        keyClick(Qt.Key_PageDown, Qt.ControlModifier)
        compare(preview.shownPage, 4, "no slide after the last")
    }
    function test_typing_a_number_goes_to_that_slide() {
        Workspace.settings.singlePage = true
        settle()
        const field = findChild(win, "pageField")
        field.begin()
        field.text = "3"
        field.finish(true)
        tryCompare(preview, "shownPage", 4, 3000)
    }

    // SL-04
    function test_steps_are_marked_on_the_pages() {
        tryVerify(() => slideMap().stepPlaces.length === 2, 3000, JSON.stringify(slideMap().stepPlaces))
        compare(slideMap().stepPlaces.map(p => p.number), [2, 3])
        compare(slideMap().stepPlaces[0].page, 1)
        verify(slideMap().stepPlaces[0].y < slideMap().stepPlaces[1].y, "in the order they show")
        setText(doc.replace("#pause\n", ""), 0)
        tryVerify(() => slideMap().stepPlaces.length === 1, 3000, "one step fewer")
    }

    // SL-05
    function test_reveal_from_step_in_the_dock() {
        toPage()
        place(at("Fourth point", 2))
        tryVerify(() => preview.pageCards.isOpen && findChild(preview.pageCards.cardItem, "revealField") !== null, 3000)
        const field = findChild(preview.pageCards.cardItem, "revealField")
        tryVerify(() => field.visible && field.enabled, 3000)
        compare(field.text, "")
        mouseClick(field)
        field.text = "2"
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("#uncover(\"2-\")[- Fourth point.]") >= 0, JSON.stringify(text()))
        compare(text().slice(cursor(), cursor() + 4), "urth", "the cursor stays on the bullet")
        tryCompare(field, "text", "2", 3000)
        mouseClick(field)
        field.text = ""
        keyClick(Qt.Key_Return)
        settle()
        compare(text(), doc, "cleared, the wrapper goes")
    }
    function test_reveal_has_nothing_to_do_on_a_slides_own_line() {
        toPage()
        place(at("Closing words", 2))
        tryVerify(() => findChild(preview.pageCards.cardItem, "revealField") !== null, 3000)
        verify(findChild(preview.pageCards.cardItem, "revealField").enabled, "a paragraph can be revealed")
    }

    // SL-06
    function test_footnote_hint_on_animated_slides() {
        toPage()
        place(at("Step note", 2))
        tryCompare(preview.pageCards, "kind", "footnote", 3000)
        verify(findChild(preview.pageCards.cardItem, "footnoteStepsHint").visible, "a slide with steps")
        place(at("Plain note", 2))
        tryCompare(preview.pageCards, "kind", "footnote", 3000)
        verify(!findChild(preview.pageCards.cardItem, "footnoteStepsHint").visible, "a slide without")
    }
}
