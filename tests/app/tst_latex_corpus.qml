import QtQuick
import QtTest
import Typstuff

// The LaTeX corpus (tests/latex) in the app (phase 12 of docs/latex-plan.md): each document
// previews without errors, a click on its text puts the cursor there in its file (an \include'd
// chapter's too), and a letter typed is built again within the budget, its time printed.
// minted is left out (it needs -shell-escape). Only in a build with LaTeX's engine.
AppCase {
    name: "LatexCorpus"

    // An edit's build, at most (PF-01's LaTeX bound; the numbers measured are in features.md).
    readonly property int editBudgetMs: 1500

    function init() {
        if (!AppTest.hasLatexEngine())
            skip("this build has no LaTeX engine")
        failOnWarning(/TypeError|ReferenceError/)
    }

    function test_a_document_data() {
        return [
            { tag: "article", file: "main.tex", needle: "perceived size" },
            { tag: "beamer", file: "main.tex", needle: "First this" },
            { tag: "thesis", file: "chapters/introduction.tex", needle: "look larger" },
            { tag: "math", file: "main.tex", needle: "parentheses" },
            { tag: "verbatim", file: "main.tex", needle: "Inline:" },
            { tag: "makeatletter", file: "main.tex", needle: "This is the" },
            { tag: "xelatex", file: "main.tex", needle: "aus dem" }
        ]
    }
    function test_a_document(data) {
        launch()
        folder = AppTest.copyFolder(AppTest.latexCorpus() + "/" + data.tag)
        verify(Workspace.openFolder(folder), "the project opens")
        tryCompare(Workspace, "mainFile", "main.tex", 5000)
        tryVerify(() => preview.pageList.count > 0 && Workspace.compileStatus.startsWith("Compiled"), 90000,
                  data.tag + ": " + Workspace.compileStatus + " " + JSON.stringify(Workspace.diagnostics.filter(d => d.error)))
        compare(Workspace.errorCount, 0, JSON.stringify(Workspace.diagnostics.filter(d => d.error)))
        openFile(data.file)
        tryVerify(() => text().indexOf(data.needle) >= 0, 5000, "the editor shows this project's " + data.file)
        settle()
        toPage()
        tryVerify(() => caretOf(at(data.needle, 2)).exact === true, 10000, "the needle shows on the pages: " + JSON.stringify(caretOf(at(data.needle, 2))))
        clickPage(at(data.needle, 2))
        compare(editor.path, data.file, "the click stays in the needle's file")
        // XeTeX's words reach PhiTeX's origins as one glyph each, so a click inside one lands on a
        // character beside it (docs/latex-plan.md, phase 12's "Not done").
        const clicked = at(data.needle, 2)
        if (data.tag === "xelatex")
            expectFail("xelatex", "PhiTeX gives XeTeX's native words one origin each")
        compare(cursor(), clicked, "the click")
        toSource()
        const typed = at(data.needle, 2)
        place(typed)
        const compiled = Workspace.compileMs
        typeRaw("x")
        tryVerify(() => caretOf(typed + 1).page !== undefined && Workspace.errorCount === 0, 20000)
        settle()
        console.log("corpus", data.tag, "edit built in", Workspace.compileMs, "ms (first build", compiled, "ms)")
        verify(Workspace.compileMs <= editBudgetMs, data.tag + ": an edit built in " + Workspace.compileMs + " ms")
    }
}
