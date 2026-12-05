import QtQuick
import QtTest
import Typstuff

// Phase 9 of docs/latex-plan.md: beamer decks (the corpus's tests/latex/beamer). Its frames as
// slides, their overlays' pages as steps (SL-04), their steps marked (SL-06), the slide
// commands (SL-01), new slides (SL-02), the outline's frames (SL-05) and a frame's speaker note
// (ED-28), Reveal from step (SL-07). Only in a build with LaTeX's engine (TYPSTUFF_LATEX).
AppCase {
    name: "LatexSlides"

    property string original: ""
    function slideMap() { return preview.pageDock.slideMap }

    function initTestCase() {
        if (!AppTest.hasLatexEngine())
            return
        launch()
        folder = AppTest.copyFolder(AppTest.latexCorpus() + "/beamer")
        verify(Workspace.openFolder(folder), "the deck opens")
        tryCompare(Workspace, "mainFile", "main.tex", 5000)
        tryVerify(() => preview.pageList.count === 8, 60000, "its pages: " + preview.pageList.count + " " + Workspace.compileStatus)
        openFile("main.tex")
        original = text()
    }
    function init() {
        if (!AppTest.hasLatexEngine())
            skip("this build has no LaTeX engine")
        failOnWarning(/TypeError|ReferenceError/)
        if (text() !== original) {
            setText(original, 0)
            tryVerify(() => Workspace.compileStatus.startsWith("Compiled in") && preview.pageList.count === 8, 20000)
        }
        tryVerify(() => slideMap().slides.length === 4, 3000, "the frames found on the pages: " + slideMap().slides.length)
        toSource()
    }

    // SL-04: the frames' pages are their steps.
    function test_frames_and_their_steps() {
        compare(slideMap().slides.map(s => s.pages.length), [1, 3, 3, 1])
        compare(slideMap().placeOf(5), { slide: 3, slides: 4, step: 2, steps: 3 })
        compare(slideMap().firstPage(4), 7)
    }
    // SL-06: where each step starts, marked on its page.
    function test_steps_are_marked() {
        const marks = slideMap().stepPlaces
        verify(marks.some(m => m.label === "2"), JSON.stringify(marks))
        verify(marks.some(m => m.label === "3"), JSON.stringify(marks))
    }
    // SL-01: a frame duplicated, moved and deleted, each one step to undo.
    function test_slide_commands() {
        place(at("Why it matters"))
        win.menuAction("slide-duplicate")
        settle()
        compare(text().split("\\begin{frame}{Why it matters}").length - 1, 2, "duplicated")
        editor.undo()
        compare(text(), original, "one step to undo")
        win.menuAction("slide-down")
        settle()
        verify(at("One step at a time") < at("Why it matters"), "moved down")
        editor.undo()
        place(at("A listing"))
        win.menuAction("slide-delete")
        settle()
        verify(text().indexOf("A listing") < 0, "deleted")
        verify(text().indexOf("\\end{document}") > 0, "the document's end stays")
    }
    // SL-02: a new frame after the cursor's, the cursor in its title.
    function test_new_slide_with_steps() {
        place(at("First this"))
        win.menuAction("slide-new-steps")
        settle()
        const made = text().indexOf("\\begin{frame}{}\n  \\begin{itemize}\n    \\item<1-> First point")
        verify(made > at("First this"), "after the frame: " + JSON.stringify(text().slice(at("First this"), at("First this") + 220)))
        cursorIs(made + "\\begin{frame}{".length, "in its title")
    }
    // SL-05: the outline's frames, an untitled one named so.
    function test_the_outline_names_the_frames() {
        const slides = Workspace.outline.filter(e => e.slide).map(e => e.text)
        compare(slides, ["Untitled slide", "Why it matters", "One step at a time", "A listing"])
    }
    // ED-28: a frame's speaker note, before its \end{frame}.
    function test_a_speaker_note_in_a_frame() {
        place(at("First this"))
        win.menuAction("insert-note")
        settle()
        verify(text().indexOf("\\uncover<3->{, and that}.\n  \\note{}\n\\end{frame}") >= 0, JSON.stringify(text().slice(at("First this"), at("First this") + 120)))
        cursorIs(after("\\note{"), "in the note")
    }
    // SL-07: an item's step changed and cleared through the dock's "Reveal from step".
    function test_reveal_from_step() {
        toPage()
        place(at("Second point", 2))
        tryVerify(() => preview.pageCards.isOpen && findChild(preview.pageCards.cardItem, "revealField") !== null, 3000)
        const field = findChild(preview.pageCards.cardItem, "revealField")
        tryVerify(() => field.visible && field.enabled, 3000, "the field, in the dock")
        compare(field.text, "2")
        mouseClick(field)
        field.text = "3"
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("\\item<3-> Second point") >= 0, text())
        tryCompare(field, "text", "3", 3000)
        mouseClick(field)
        field.text = ""
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("\\item Second point") >= 0, text())
    }
}
