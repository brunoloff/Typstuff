import QtQuick
import QtTest
import Typstuff

// Phase 12 of docs/latex-plan.md, starting out with LaTeX: Settings' LaTeX page (ST-01: the
// engine, TeX Live, Shelf, box warnings), box warnings hidden and shown (CP-14), the new file's
// .tex (PR-09), a new project's article (PR-01) and the About box's licence (LY-12). Only in a build with LaTeX's engine.
AppCase {
    name: "LatexStart"

    readonly property string doc: "\\documentclass{article}\n\\begin{document}\n"
        + "\\hbox to 10pt{Far too many words for so small a box.}\n\n\\end{document}\n"

    function initTestCase() {
        if (!AppTest.hasLatexEngine())
            return
        launch()
        folder = AppTest.makeProject({ "main.tex": doc })
        verify(Workspace.openFolder(folder), "the project opens")
        tryVerify(() => preview.pageList.count > 0, 60000, "the pages: " + Workspace.compileStatus)
        openFile("main.tex")
    }
    function init() {
        if (!AppTest.hasLatexEngine())
            skip("this build has no LaTeX engine")
        failOnWarning(/TypeError|ReferenceError/)
    }

    // ST-01: the LaTeX page finds TeX Live, and its engine choice is kept.
    function test_the_settings_page() {
        const dialog = win.settingsDialogItem
        dialog.openPage("latex")
        try {
            settle(100)
            verify(Workspace.latexEngine)
            const found = findChild(dialog.contentItem, "texLiveFound")
            verify(found.text.startsWith("Found in "), found.text)
            const engine = findChild(dialog.contentItem, "latexProgram")
            engine.activated(1)
            compare(Workspace.settings.latexProgram, "xelatex")
            engine.activated(0)
            compare(Workspace.settings.latexProgram, "pdflatex")
            compare(Workspace.texLiveIn("/nowhere"), "", "no tex there")
        } finally {
            dialog.close()
        }
    }
    // CP-14: the overfull box is counted, not listed, until shown.
    function test_box_warnings_are_hidden_until_shown() {
        tryVerify(() => Workspace.boxWarningCount > 0, 10000, "the overfull box: " + JSON.stringify(Workspace.diagnostics))
        verify(!Workspace.diagnostics.some(d => d.message.startsWith("Overfull")), "not listed")
        Workspace.settings.boxWarnings = true
        try {
            tryVerify(() => Workspace.diagnostics.some(d => d.message.startsWith("Overfull")), 3000, "listed once shown")
        } finally {
            Workspace.settings.boxWarnings = false
        }
        tryVerify(() => !Workspace.diagnostics.some(d => d.message.startsWith("Overfull")), 3000, "hidden again")
    }
    // PR-09: a new file's extension is the document's (.tex), and either can be chosen.
    function test_a_new_file_is_tex() {
        win.menuAction("new")
        settle(100)
        const choice = findChild(win, "newFileExtension")
        verify(choice !== null, "the extension's choice")
        compare(choice.currentIndex, 1, ".tex for a LaTeX document")
        keyClick(Qt.Key_Escape)
        verify(Workspace.newFile("chapter"))
        verify(Workspace.files.includes("chapter.tex"), "made with .tex: " + JSON.stringify(Workspace.files))
    }
    // PR-01: a new project, a LaTeX article, opens and compiles.
    function test_a_new_project_is_an_article() {
        const where = folder + "-new"
        verify(Workspace.newProject(where, "latex-article"), Workspace.message)
        tryCompare(Workspace, "mainFile", "main.tex", 5000)
        tryVerify(() => preview.pageList.count === 1 && Workspace.errorCount === 0, 60000, Workspace.compileStatus)
        verify(!Workspace.newProject(where, "latex-article"), "not where files are")
        verify(Workspace.openFolder(folder), "back to the test's project")
        tryVerify(() => preview.pageList.count > 0, 60000)
        openFile("main.tex")
    }
    // LY-12: a build with LaTeX's engine says it is AGPL, and links its source.
    function test_the_about_box_states_the_agpl() {
        win.menuAction("about")
        settle(100)
        const licence = findChild(win, "licence")
        verify(licence !== null, "the About box's licence")
        verify(licence.text.indexOf("GNU Affero General Public License") >= 0, licence.text)
        verify(Workspace.sourceUrl.startsWith("https://github.com/brunoloff/Typstuff"), Workspace.sourceUrl)
        verify(licence.text.indexOf(Workspace.sourceUrl) >= 0, "links the source")
        keyClick(Qt.Key_Escape)
    }
}
