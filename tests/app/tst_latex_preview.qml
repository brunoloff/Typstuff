import QtQuick
import QtTest
import Typstuff

// Phase 4 of docs/latex-plan.md (M1): LaTeX projects of the corpus (tests/latex) compiled by
// PhiTeX and previewed live: their pages (CP-03), an edit compiled again (CP-01), an error in the
// source and on the pages and gone once fixed (CP-14, CP-15), the status of a slow rebuild
// (CP-02), warnings that come once the typing pauses, XeLaTeX, and Export PDF (PR-19). Only in a
// build with LaTeX's engine (TYPSTUFF_LATEX).
AppCase {
    name: "LatexPreview"

    function initTestCase() {
        if (AppTest.hasLatexEngine())
            launch()
    }
    function init() {
        if (!AppTest.hasLatexEngine())
            skip("this build has no LaTeX engine")
    }

    // A corpus project, open, its pages compiled (the first build may make the format).
    function openCorpus(project) {
        folder = AppTest.copyFolder(AppTest.latexCorpus() + "/" + project)
        verify(folder !== "", "the corpus project was copied")
        verify(Workspace.openFolder(folder), "the project opens")
        tryCompare(Workspace, "mainFile", "main.tex", 5000)
        tryVerify(() => preview.pageList.count > 0, 60000, "the pages: " + Workspace.compileStatus + " " + Workspace.message
                  + " " + JSON.stringify(Workspace.diagnostics))
        tryVerify(() => editor.path === "main.tex", 5000)
        settle()
    }
    function errors() { return Workspace.diagnostics.filter(d => d.error) }

    function test_an_article_previews_and_follows_an_edit() {
        openCorpus("article")
        compare(Workspace.language.id, "latex")
        compare(preview.pageList.count, 2)
        compare(errors().length, 0, JSON.stringify(Workspace.diagnostics))
        verify(Workspace.compileStatus.startsWith("Compiled in"), Workspace.compileStatus)
        toSource()
        place(at("We fit the model"))
        const before = Workspace.compileMs
        type("Indeed, ")
        tryVerify(() => Workspace.compileStatus.startsWith("Compiled in") && errors().length === 0, 10000,
                  Workspace.compileStatus)
        verify(text().indexOf("Indeed, We fit") >= 0)
        verify(Workspace.compileMs < 5000, "an edit is quick: " + Workspace.compileMs + " ms (was " + before + ")")
    }

    function test_an_error_shows_in_the_source_and_on_the_pages() {
        openCorpus("math")
        toSource()
        place(at("Dollars"))
        typeRaw("\\nosuchcommand ")
        tryVerify(() => errors().length > 0, 10000, "the error: " + JSON.stringify(Workspace.diagnostics))
        const e = errors()[0]
        compare(e.path, "main.tex")
        verify(e.message.indexOf("Undefined control sequence") >= 0, e.message)
        compare(e.line, text().substring(0, at("\\nosuchcommand")).split("\n").length)
        const caret = Workspace.carets.caretAt(e.path, e.start)
        compare(caret.page, 0, "the error's place on the pages: " + JSON.stringify(caret))
        verify(caret.x > 0 && caret.top > 0)
        // Fixed: gone.
        for (let i = 0; i < "\\nosuchcommand ".length; ++i)
            keyClick(Qt.Key_Backspace)
        tryVerify(() => errors().length === 0, 10000, JSON.stringify(Workspace.diagnostics))
    }

    function test_a_preamble_edit_says_it_rebuilds_everything() {
        openCorpus("makeatletter")
        let notes = []
        const seen = () => { if (Workspace.compileNote !== "") notes.push(Workspace.compileNote) }
        Workspace.compileStatusChanged.connect(seen)
        toSource()
        place(at("\\makeatletter"))
        typeRaw("\\usepackage{amssymb}")
        tryVerify(() => notes.length > 0, 10000, "a slow rebuild is said")
        verify(notes[0].indexOf("whole document") >= 0, notes[0])
        tryVerify(() => Workspace.compileNote === "" && Workspace.compileStatus.startsWith("Compiled in"), 30000)
        Workspace.compileStatusChanged.disconnect(seen)
    }

    function test_warnings_come_once_the_typing_pauses() {
        openCorpus("thesis")
        toSource()
        place(at("\\backmatter"))
        typeRaw("See \\ref{nowhere}.")
        tryVerify(() => Workspace.diagnostics.some(d => !d.error && d.message.indexOf("nowhere") >= 0), 20000,
                  "the undefined reference's warning: " + JSON.stringify(Workspace.diagnostics))
    }

    function test_xelatex_previews() {
        openCorpus("xelatex")
        compare(preview.pageList.count, 1)
        compare(errors().length, 0, JSON.stringify(Workspace.diagnostics))
    }

    function test_export_pdf_is_the_builds() {
        openCorpus("verbatim")
        const out = AppTest.makeProject({})
        Workspace.exportPdf("file://" + out + "/doc.pdf")
        tryVerify(() => AppTest.exists(out, "doc.pdf"), 10000, "the PDF is written")
        verify(AppTest.readFile(out, "doc.pdf").startsWith("%PDF"))
    }

    // HI-06: a past commit previewed by a second session of LaTeX's engine.
    function test_a_past_commit_previews() {
        folder = AppTest.makeProject({ "main.tex": "\\documentclass{article}\n\\begin{document}\nOne page.\n\\end{document}\n" }, true)
        verify(Workspace.openFolder(folder))
        tryVerify(() => preview.pageList.count === 1, 60000, Workspace.compileStatus)
        toSource()
        place(at("\\end{document}"))
        typeRaw("\\newpage Two. ")
        tryVerify(() => preview.pageList.count === 2, 20000, Workspace.compileStatus)
        Workspace.history.refresh()
        tryVerify(() => Workspace.history.groups.length > 0, 5000)
        Workspace.previewCommit(Workspace.history.groups[0].commits[0].hash)
        tryVerify(() => Workspace.previewing !== "", 5000)
        tryVerify(() => preview.pageList.count === 1, 30000, "the commit's pages")
        Workspace.exitPreview()
        tryVerify(() => preview.pageList.count === 2, 5000)
    }
}
