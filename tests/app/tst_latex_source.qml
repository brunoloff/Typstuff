import QtQuick
import QtTest
import Typstuff

// A LaTeX project's source (phase 3 of docs/latex-plan.md): its language, the outline from the
// syntax tree across \include (NV-01), `%` comments (ED-32) and a label's references (ED-22).
// No pages yet: this build has no LaTeX engine.
AppCase {
    name: "LatexSource"

    readonly property string doc: "\\documentclass{article}\n\\begin{document}\n"
        + "\\section{Intro}\\label{sec:intro}\nSee \\ref{sec:intro}.\n"
        + "\\begin{figure}\\caption{A cat}\\end{figure}\n\\include{chapter}\n\\end{document}\n"

    function initTestCase() {
        launch()
        folder = AppTest.makeProject({ "main.tex": doc, "chapter.tex": "\\section{Chapter one}\nText.\n" })
        verify(Workspace.openFolder(folder), "the project opens")
        tryVerify(() => editor.path === "main.tex", 5000, "the main file is open: " + editor.path)
        settle()
    }

    function test_the_document_is_latex() {
        compare(Workspace.mainFile, "main.tex")
        compare(Workspace.language.id, "latex")
        compare(editor.language.commentMarker, "%")
        verify(editor.language.formatBar, "the format bar is LaTeX's too")
        verify(Workspace.languageOf("refs.bib").id === "plain")
    }

    function test_the_outline_reads_across_includes() {
        tryVerify(() => Workspace.outline.length > 0, 3000)
        const o = Workspace.outline
        const headings = o.filter(e => e.kind === "heading").map(e => e.path + ": " + e.text)
        compare(headings, ["main.tex: Intro", "chapter.tex: Chapter one"])
        verify(o.some(e => e.kind === "figure" && e.text === "A cat"), JSON.stringify(o))
        verify(o.some(e => e.kind === "label" && e.text === "sec:intro"), JSON.stringify(o))
    }

    function test_percent_comments_lines() {
        openFile("chapter.tex")
        setText("\\section{Chapter one}\nText.\n", 0)
        toSource()
        place(at("Text."))
        press(Qt.Key_Slash, Qt.ControlModifier)
        verify(text().indexOf("\n% Text.\n") >= 0, JSON.stringify(text()))
        press(Qt.Key_Z, Qt.ControlModifier)
        openFile("main.tex")
    }

    function test_a_labels_references() {
        const found = Workspace.labelReferences("sec:intro")
        compare(found.length, 2, JSON.stringify(found))
        verify(found[0].definition && !found[1].definition, JSON.stringify(found))
        compare(found[1].position, doc.indexOf("\\ref"))
    }
}
