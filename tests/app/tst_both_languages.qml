import QtQuick
import QtTest
import Typstuff

// Shared features run over both languages, data-driven (phase 12 of docs/latex-plan.md): one
// document, written in Typst and in LaTeX, and each feature's test a row per language. The
// LaTeX rows skip in a build without LaTeX's engine.
AppCase {
    name: "BothLanguages"

    readonly property var docs: ({
        typst: { file: "main.typ", text: "= Intro <sec:intro>\nFirst words here and more words.\n\n"
                 + "Math $x + 1$ inline.\n\nSee #link(\"https://example.org\")[the site].\n\n"
                 + "== Second\nLast line.\n" },
        latex: { file: "main.tex", text: "\\documentclass{article}\n\\usepackage{hyperref}\n\\begin{document}\n"
                 + "\\section{Intro}\\label{sec:intro}\nFirst words here and more words.\n\n"
                 + "Math $x + 1$ inline.\n\nSee \\href{https://example.org}{the site}.\n\n"
                 + "\\subsection{Second}\nLast line.\n\\end{document}\n" }
    })
    property var folders: ({})

    function initTestCase() {
        launch()
        for (const language of ["typst", "latex"])
            if (language === "typst" || AppTest.hasLatexEngine())
                folders[language] = AppTest.makeProject({ [docs[language].file]: docs[language].text })
    }
    function init() { failOnWarning(/TypeError|ReferenceError/) }
    function languages_data() { return [{ tag: "typst" }, { tag: "latex" }] }

    // The language's project open, its text as written, the cursor in the source.
    function use(language) {
        if (language === "latex" && !AppTest.hasLatexEngine())
            skip("this build has no LaTeX engine")
        const doc = docs[language]
        if (Workspace.folder !== folders[language]) {
            verify(Workspace.openFolder(folders[language]), "the " + language + " project opens")
            tryCompare(Workspace, "mainFile", doc.file, 5000)
            openFile(doc.file)
        }
        if (text() !== doc.text)
            setText(doc.text, 0)
        tryVerify(() => preview.pageList.count > 0 && Workspace.errorCount === 0, 60000,
                  language + "'s pages: " + Workspace.compileStatus)
        settle()
        toSource()
    }

    // ED-01: typing in the source reaches the pages.
    function test_typing_shows_on_the_pages_data() { return languages_data() }
    function test_typing_shows_on_the_pages(data) {
        use(data.tag)
        place(after("First words"))
        type(" fresh")
        tryVerify(() => caretOf(at("fresh")).page === 0, 20000, "the new word shows on the pages")
    }
    // CU-06: a click on the pages puts the cursor at that text.
    function test_a_click_on_the_pages_data() { return languages_data() }
    function test_a_click_on_the_pages(data) {
        use(data.tag)
        toPage()
        clickPage(at("more"))
        cursorIs(at("more"), "the click")
    }
    // PG-01: typing on the pages edits the source where the caret is.
    function test_typing_on_the_pages_data() { return languages_data() }
    function test_typing_on_the_pages(data) {
        use(data.tag)
        toPage()
        place(at("more"))
        typeRaw("X")
        verify(text().indexOf("Xmore") >= 0, JSON.stringify(text().slice(at("First"), at("First") + 40)))
    }
    // FM-02: bold on a selection, in the file's own markup.
    function test_bold_data() {
        return [{ tag: "typst", bold: "*more*" }, { tag: "latex", bold: "\\textbf{more}" }]
    }
    function test_bold(data) {
        use(data.tag)
        editor.select(at("more"), after("more"))
        editor.format("bold")
        settle()
        verify(text().indexOf(data.bold) >= 0, JSON.stringify(text().slice(at("First"), at("First") + 50)))
    }
    // NV-01: the outline lists the headings.
    function test_the_outline_data() { return languages_data() }
    function test_the_outline(data) {
        use(data.tag)
        const titles = () => Workspace.outline.filter(e => e.kind === "heading").map(e => e.text)
        tryVerify(() => titles().includes("Intro") && titles().includes("Second"), 5000, JSON.stringify(titles()))
    }
    // ML-01: the cursor in inline math on the pages opens the math lens.
    function test_the_math_lens_data() { return languages_data() }
    function test_the_math_lens(data) {
        use(data.tag)
        toPage()
        place(at("x + 1", 1))
        tryVerify(() => preview.mathLens.isOpen, 3000, "the lens opens")
    }
    // LK-01: the cursor in a link's text on the pages opens the link card.
    function test_the_link_card_data() { return languages_data() }
    function test_the_link_card(data) {
        use(data.tag)
        toPage()
        place(at("the site", 2))
        tryVerify(() => preview.linkCard.isOpen, 3000, "the link card opens")
    }
    // CP-14: an error is listed at its place, and goes when undone.
    function test_an_error_is_listed_data() {
        return [{ tag: "typst", error: " #nope" }, { tag: "latex", error: " \\nope" }]
    }
    function test_an_error_is_listed(data) {
        use(data.tag)
        place(after("Last line."))
        typeRaw(data.error)
        tryVerify(() => Workspace.errorCount > 0, 20000, "the error: " + Workspace.compileStatus)
        const error = Workspace.diagnostics.find(d => d.error)
        compare(error.path, docs[data.tag].file)
        verify(error.start >= at("Last line.") && error.start <= after(data.error.trim()), "at its place: " + JSON.stringify(error))
        setText(docs[data.tag].text, 0)
        tryVerify(() => Workspace.errorCount === 0, 20000, "gone")
    }
    // ED-32: Ctrl+/ comments the line out with the language's marker.
    function test_comment_a_line_data() {
        return [{ tag: "typst", marked: "// Last line." }, { tag: "latex", marked: "% Last line." }]
    }
    function test_comment_a_line(data) {
        use(data.tag)
        place(at("Last line"))
        press(Qt.Key_Slash, Qt.ControlModifier)
        verify(text().indexOf(data.marked) >= 0, JSON.stringify(text().slice(-40)))
    }
    // ED-23: Alt+Up moves the line above the heading's.
    function test_move_a_line_data() { return languages_data() }
    function test_move_a_line(data) {
        use(data.tag)
        place(at("Last line"))
        press(Qt.Key_Up, Qt.AltModifier)
        verify(at("Last line") < at("Second"), JSON.stringify(text().slice(-60)))
    }
}
