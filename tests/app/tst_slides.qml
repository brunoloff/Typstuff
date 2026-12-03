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
        place(at("Fourth"))
        win.paletteItem.open()
        verify(win.paletteItem.results.some(r => r.action === "slide-duplicate" && !r.disabled))
        verify(win.paletteItem.results.some(r => r.action === "slide-new-steps" && r.group === "Insert"))
        win.paletteItem.close()
    }
    // SL-01: outside a slide the palette's commands on the slide are greyed and do nothing; the
    // others (next slide) are not.
    function test_palette_greys_slide_commands_outside_a_slide() {
        place(at("#let pause"))
        win.paletteItem.open()
        const dup = win.paletteItem.results.find(r => r.action === "slide-duplicate")
        verify(dup.disabled, "greyed")
        verify(!win.paletteItem.results.find(r => r.action === "slide-next").disabled, "next slide still goes")
        win.paletteItem.choose(dup)
        verify(win.paletteItem.opened, "a greyed one is not chosen")
        compare(text(), doc)
        win.paletteItem.close()
    }
    // SL-01: the palette's and the dock's commands say what they did with Undo, as the outline's.
    function test_slide_commands_say_so_with_undo() {
        place(at("Fourth"))
        win.menuAction("slide-duplicate")
        const toast = findChild(editor, "toastAction")
        tryVerify(() => toast !== null && toast.visible && toast.text === "Undo", 2000)
        compare(findChild(editor, "toast").text, "Duplicated slide “Two”")
        mouseClick(toast)
        compare(text(), doc, "undone")
        toPage()
        place(at("Fourth", 2))
        tryVerify(() => preview.pageCards.isOpen && findChild(preview.pageCards.cardItem, "slideUp") !== null, 3000)
        mouseClick(findChild(preview.pageCards.cardItem, "slideUp"))
        tryCompare(findChild(editor, "toast"), "text", "Moved up slide “Two”", 2000)
        editor.undo()
        compare(text(), doc)
    }
    // SL-02, ED-25: in a deck, Insert lists the new slides first, after a line what an article
    // has too (no theorems nor proofs).
    function test_insert_menu_puts_the_slides_first() {
        const menu = findChild(win, "insertMenu")
        tryCompare(menu.itemAt(0), "text", "New slide", 3000)
        const line = [...Array(menu.count).keys()].find(i => menu.itemAt(i).text === undefined)
        verify(line > 0, "a line between")
        compare(menu.itemAt(line + 1).text, "Numbered equation, with a label")
        for (let i = 0; i < menu.count; ++i)
            verify(!/Theorem|Lemma|Corollary|Definition|Proof/.test(menu.itemAt(i).text ?? ""), "an article's: " + menu.itemAt(i).text)
    }
    function test_new_slide_with_steps_goes_after_the_slide() {
        place(at("First point"))
        win.menuAction("slide-new-steps")
        verify(text().indexOf("Second point.\n]\n\n#slide(title: [])[\n- First point\n#pause") >= 0, JSON.stringify(text()))
        compare(text().slice(cursor() - "#slide(title: [".length, cursor() + 2), "#slide(title: [])", "the cursor in its title")
    }

    // SL-02: Tab goes from a new slide's title to the places in its body, each one's words
    // selected to type over; after the last Tab is Tab again.
    function test_tab_goes_through_a_new_slides_places() {
        place(at("First point"))
        win.menuAction("slide-new-steps")
        typeRaw("Plan")
        press(Qt.Key_Tab)
        compare(editor.selectedText, "First point")
        typeRaw("Alpha")
        press(Qt.Key_Tab)
        compare(editor.selectedText, "Second point")
        press(Qt.Key_Tab)
        compare(editor.selectedText, "Third point")
        typeRaw("Wrap up")
        const before = text()
        press(Qt.Key_Tab)
        compare(text(), before, "after the last place, Tab goes out of the slide (round 25: it typed a tab)")
        compare(text().slice(cursor() - "- Wrap up\n]".length, cursor()), "- Wrap up\n]", "after the new slide")
        press(Qt.Key_Tab)
        verify(text() !== before && editor.selectedText === "", "then Tab types as it does")
        verify(text().indexOf("#slide(title: [Plan])[\n- Alpha\n#pause\n- Second point") >= 0, JSON.stringify(text()))
    }
    // SL-02: the cursor gone elsewhere, Tab no longer jumps into the new slide.
    function test_tab_after_leaving_a_new_slide_is_tab() {
        place(at("First point"))
        win.menuAction("slide-new-formula")
        place(at("Closing words"))
        const before = text()
        press(Qt.Key_Tab)
        compare(editor.selectedText, "")
        compare(text().length, before.length + 1, "a tab typed")
        compare(text().indexOf("a^2 + b^2"), before.indexOf("a^2 + b^2"))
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
    // SL-05: a title cut short shows whole under its row, inside the window; an untitled
    // slide is named, never an empty row.
    function test_outline_tooltip_and_untitled_slide() {
        setText(doc.replace("[Three]", "[Three is a title far too long to fit in the outline's narrow rows]")
                + "\n#slide(title: [])[\nNothing yet.\n]\n", 0)
        win.showPanel("outline")
        const rows = findChild(win.sidePanelItem.outlinePanel, "outlineRows")
        tryVerify(() => rows.model.some(e => e.text === "Untitled slide"), 5000, JSON.stringify(rows.model))
        const i = rows.model.findIndex(e => e.text.startsWith("Three"))
        tryVerify(() => rows.itemAtIndex(i) !== null, 2000)
        const row = rows.itemAtIndex(i)
        const tip = findChild(row, "outlineTip")
        mouseMove(win.contentItem, 5, 5)
        mouseMove(row, 40, 10)
        tryVerify(() => tip.visible, 3000, "the whole title on hover")
        const place = tip.contentItem.mapToItem(null, 0, 0)
        verify(place.x >= row.mapToItem(null, 0, 0).x && place.y >= row.mapToItem(null, 0, row.height).y,
               "under the row: " + JSON.stringify(place))
        mouseMove(win.contentItem, 10, win.height - 10)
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
    // On the pages, from the slide in view (from the source, from the cursor's: tst_slide_follow).
    function test_next_slide_skips_the_steps() {
        Workspace.settings.singlePage = true
        toPage()
        preview.showPage(1)
        win.menuAction("slide-next")
        tryCompare(preview, "shownPage", 4, 3000)
        win.menuAction("slide-previous")
        tryCompare(preview, "shownPage", 1, 3000)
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
        compare(field.placeholderText, "Slide 1–3", "what to type")
        field.text = "3"
        field.finish(true)
        tryCompare(preview, "shownPage", 4, 3000)
    }
    // SL-04, LY-18: on the page side Ctrl+G takes the cursor to the slide as Ctrl+PgDown does (the
    // outline and the dock follow the cursor), even to the slide shown by looking (the arrows).
    function test_ctrl_g_takes_the_cursor_to_the_slide() {
        Workspace.settings.singlePage = true
        toPage()
        place(at("First point"))
        const field = findChild(win, "pageField")
        keyClick(Qt.Key_G, Qt.ControlModifier)
        tryVerify(() => field.activeFocus, 2000, "Ctrl+G: the field")
        typeRaw("3")
        keyClick(Qt.Key_Return)
        tryCompare(preview, "shownPage", 4, 3000)
        tryVerify(() => cursor() > at("#slide(title: [Three]"), 3000, "the cursor on slide Three: " + cursor())
        compare(win.cursorSide, "page", "still typing on the pages")
        preview.showPage(0) // looking at slide One, the cursor stays on Three
        settle()
        verify(cursor() > at("#slide(title: [Three]"))
        field.begin()
        field.text = "1"
        field.finish(true)
        tryVerify(() => cursor() < at("#slide(title: [Two]"), 3000, "the cursor on the slide shown: " + cursor())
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

    // SL-06, PG-18: the steps' marks sit outside the page's left edge, the paragraphs' handle inside
    // it: the two never overlap; steps starting at one height share one mark.
    function test_step_marks_clear_of_the_handle() {
        toPage()
        tryVerify(() => slideMap().stepPlaces.length === 2, 3000)
        const second = slideMap().stepPlaces[0]
        tryVerify(() => findChild(preview.pageList.itemAtIndex(second.page), "stepMark") !== null, 3000)
        const mark = findChild(preview.pageList.itemAtIndex(second.page), "stepMark")
        verify(mark.x + mark.width <= 0, "outside the page: " + mark.x)
        const c = caretOf(at("Fourth point"))
        const p = pagePoint(c.page, c.x + 2, c.top + c.height / 2)
        mouseMove(preview.pageMouseArea, p.x, p.y)
        const handle = preview.pageHover.handle
        const grip = findChild(handle, "blockHandle")
        tryVerify(() => grip.visible && handle.block !== null, 2000, "the handle beside the bullet")
        const markRight = mark.mapToItem(grip.parent, mark.width, 0).x
        verify(grip.x >= markRight, "the handle right of the mark: " + grip.x + " vs " + markRight)
        setText(doc.replace("steps: 3", "steps: 4").replace("#uncover(\"3-\")[- Fifth point.]", "#uncover(\"3-\")[- Fifth #uncover(\"4-\")[point.]]"), 0)
        tryVerify(() => slideMap().stepPlaces.length === 2 && slideMap().stepPlaces[1].label === "3,4", 3000,
                  JSON.stringify(slideMap().stepPlaces))
    }

    // SL-06: a step the slide never reaches (typslides counts only the #uncover and #only at the
    // slide's top level: one inside another asks for steps it never makes) is marked apart, as a
    // warning, at the top of the slide's last page; none when every step shows.
    function test_steps_past_the_slides_pages_are_marked() {
        setText(doc.replace("#uncover(\"3-\")[- Fifth point.]", "#uncover(\"3-\")[- Fifth point. #uncover(\"5-\")[Sixth.]]"), 0)
        tryVerify(() => slideMap().stepPlaces.some(p => p.past !== undefined), 3000, JSON.stringify(slideMap().stepPlaces))
        const past = slideMap().stepPlaces.filter(p => p.past !== undefined)
        compare(past.length, 1)
        compare([past[0].numbers, past[0].past, past[0].page], [[5], 3, 3], "step 5 of a slide of 3, on its last page")
        compare(slideMap().stepPlaces.filter(p => p.past === undefined).map(p => p.label), ["2", "3"], "the others as they were")
        toPage()
        tryVerify(() => findChild(preview.pageList.itemAtIndex(3), "stepMark") !== null, 3000)
        const mark = findChild(preview.pageList.itemAtIndex(3), "stepMark")
        verify(mark.past && mark.pastTip.indexOf("subslides: 5") >= 0, mark.pastTip)
        setText(doc, 0)
        tryVerify(() => slideMap().stepPlaces.length === 2 && slideMap().stepPlaces.every(p => p.past === undefined), 3000)
    }

    // SL-04: the arrows under the pages say which way they go.
    function test_page_arrows_say_their_way() {
        Workspace.settings.singlePage = true
        toPage()
        place(at("Fourth point", 2))
        const previous = findChild(preview.pageDock, "previousPage")
        const next = findChild(preview.pageDock, "nextPage")
        tryVerify(() => previous.visible && next.visible, 3000)
        compare(previous.tip, "Previous page (Ctrl+PgUp: previous slide)")
        compare(next.tip, "Next page (Ctrl+PgDown: next slide)")
    }

    // SL-01: Ctrl+Alt+Up and Ctrl+Alt+Down move the slide at the cursor, from either side, as
    // the Edit menu's rows; outside a slide nothing moves.
    function test_ctrl_alt_arrows_move_the_slide_data() {
        return [{ tag: "source", side: "source" }, { tag: "pages", side: "page" }]
    }
    function test_ctrl_alt_arrows_move_the_slide(data) {
        if (data.side === "page")
            toPage()
        place(at("Third point", 3))
        keyClick(Qt.Key_Down, Qt.ControlModifier | Qt.AltModifier)
        compare(titles(), ["One", "Three", "Two"])
        compare(text().slice(cursor(), cursor() + 8), "rd point", "the cursor stays in the slide")
        keyClick(Qt.Key_Up, Qt.ControlModifier | Qt.AltModifier)
        keyClick(Qt.Key_Up, Qt.ControlModifier | Qt.AltModifier)
        compare(titles(), ["Two", "One", "Three"])
        findChild(win, "slideUpItem").triggered()
        compare(titles(), ["Two", "One", "Three"], "the first stays first")
        setText(doc, 0)
        place(at("#let pause"))
        keyClick(Qt.Key_Up, Qt.ControlModifier | Qt.AltModifier)
        compare(text(), doc, "outside a slide nothing moves")
    }

    // SL-01: the dock's Delete keeps the pages where the slide was, the cursor on the first text
    // of the slide now there (the next, or the one before for the last), its tools in the dock.
    function test_dock_delete_stays_in_place_data() {
        return [{ tag: "a slide before others", from: "Third point", lands: "#slide(title: [Three]" },
                { tag: "the last slide", from: "Closing words", lands: "#slide(title: [Two]" }]
    }
    function test_dock_delete_stays_in_place(data) {
        Workspace.settings.singlePage = true
        toPage()
        place(at(data.from, 2))
        tryVerify(() => preview.pageCards.isOpen && findChild(preview.pageCards.cardItem, "slideDelete") !== null, 3000)
        const button = findChild(preview.pageCards.cardItem, "slideDelete")
        tryVerify(() => button.visible, 2000)
        mouseClick(button)
        settle()
        verify(cursor() > at(data.lands), "the cursor in the slide now there: "
               + JSON.stringify(text().slice(cursor() - 10, cursor() + 10)))
        compare(win.cursorSide, "page", "still on the pages")
        tryVerify(() => myCaret() !== null && myCaret().page === preview.shownPage, 3000, "the cursor shown on the page in view")
        tryVerify(() => preview.pageCards.isOpen, 3000, "the dock shows what is there")
        const counter = findChild(win, "pageCounter")
        tryVerify(() => counter.text.startsWith("Slide 2 of 2"), 3000, "where the slide was: " + counter.text)
    }
    // SL-01: Esc closing the pages' right-click menu leaves the pages active, the dock as it was.
    function test_escape_after_a_page_menu() {
        toPage()
        place(at("Third point", 2))
        tryVerify(() => preview.pageCards.isOpen, 3000)
        const c = caretOf(cursor())
        const p = pagePoint(c.page, c.x + 0.3, c.top + c.height / 2)
        mouseClick(preview.pageMouseArea, p.x, p.y, Qt.RightButton)
        tryVerify(() => preview.pageMenu.opened, 2000, "the menu")
        keyClick(Qt.Key_Escape)
        tryVerify(() => !preview.pageMenu.visible, 2000)
        settle()
        compare(win.cursorSide, "page")
        verify(editor.editorFocused, "the keys go to the text again")
        tryVerify(() => preview.pageCards.isOpen, 2000, "the dock's tools stay")
        const before = cursor()
        type("x")
        compare(text().slice(before, before + 1), "x", "typing goes on at the cursor")
    }

    // SL-07: a bullet after a #pause shows its step, and moves by the #pause lines above it; one
    // in an #uncover has that changed, and cleared, the wrapper goes.
    function test_reveal_from_step_in_the_dock() {
        toPage()
        place(at("Fourth point", 2))
        tryVerify(() => preview.pageCards.isOpen && findChild(preview.pageCards.cardItem, "revealField") !== null, 3000)
        const field = findChild(preview.pageCards.cardItem, "revealField")
        tryVerify(() => field.visible && field.enabled, 3000)
        compare(field.text, "2", "after one #pause")
        mouseClick(field)
        field.text = "3"
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("#pause\n#pause\n- Fourth point.") >= 0, JSON.stringify(text()))
        compare(text().slice(cursor(), cursor() + 4), "urth", "the cursor stays on the bullet")
        tryCompare(field, "text", "3", 3000)
        mouseClick(field)
        field.text = "2"
        keyClick(Qt.Key_Return)
        settle()
        compare(text(), doc, "back a step: the pause added goes")
        place(at("Fifth point", 2))
        tryCompare(field, "text", "3", 3000)
        mouseClick(field)
        field.text = ""
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("\n- Fifth point.\n]") >= 0, "cleared, the wrapper goes: " + JSON.stringify(text()))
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
