import QtQuick
import QtTest
import Typstuff

// Phase 6 of docs/latex-plan.md: the source editor for a LaTeX project. Completions of commands,
// environments, labels and keys (SY-04, SY-05, SY-06, SY-11), Enter in a list (ED-07), \( typed
// in pairs (ED-24), going to definitions (ED-20) and a label's references (ED-22), what labels
// mark (NV-15), the section in the top bar (NV-16), moving sections (ED-31), the Insert menu's
// parts (ED-25, PR-18) and the documentation link (LY-13). Only in a build with LaTeX's engine
// (TYPSTUFF_LATEX), for the pages.
AppCase {
    name: "LatexEditor"

    readonly property string mainText:
        "\\documentclass{article}\n\\usepackage{amsthm}\n\\newcommand{\\R}{\\mathbb{R}}\n"
        + "\\newtheorem{lemma}{Lemma}\n\\begin{document}\n\\section{Intro}\\label{sec:intro}\n"
        + "First paragraph.\n\n\\begin{itemize}\n  \\item One\n\\end{itemize}\n\n"
        + "\\section{Methods}\nSee \\ref{sec:intro} and $\\R$.\n\nLast line.\n\n\\end{document}\n"
    readonly property string bib: "@book{knuth84,\n  author = {Knuth, Donald},\n  title = {The TeXbook},\n  year = {1984},\n}\n"

    function initTestCase() {
        if (!AppTest.hasLatexEngine())
            return
        launch()
        folder = AppTest.makeProject({ "main.tex": mainText, "refs.bib": bib })
        verify(Workspace.openFolder(folder), "the project opens")
        tryCompare(Workspace, "mainFile", "main.tex", 5000)
        tryVerify(() => preview.pageList.count > 0, 60000, "the pages: " + Workspace.compileStatus)
        openFile("main.tex")
    }
    function init() {
        if (!AppTest.hasLatexEngine())
            skip("this build has no LaTeX engine")
        if (text() !== mainText)
            setText(mainText, 0)
        toSource()
    }
    function labels() { return editor.completionPopup.items.map(i => i.label) }
    function completesWith(label) {
        tryVerify(() => editor.completionPopup.visible && labels().indexOf(label) >= 0, 5000,
                  label + " offered: " + JSON.stringify(labels()))
    }
    function inMarkup() { tryVerify(() => editor.styles.mode === "markup", 2000, "the mode: " + editor.styles.mode) }

    // SY-04, SY-05: a command's name completes; its argument is the place to type.
    function test_a_command_completes() {
        place(after("Last line."))
        typeRaw(" \\sec")
        completesWith("\\section")
        press(Qt.Key_Return)
        verify(text().indexOf("Last line. \\section{title}") >= 0, JSON.stringify(text().slice(-60)))
        cursorIs(at("title}"), "at its title")
    }
    function test_maths_commands_in_math() {
        place(after("$\\R"))
        typeRaw("\\fr")
        completesWith("\\frac")
        press(Qt.Key_Escape)
        place(after("Last line."))
        typeRaw(" \\fr")
        settle(300)
        verify(!labels().includes("\\frac") || !editor.completionPopup.visible, "not in prose")
    }
    // \begin{…} completes with its body and \end.
    function test_begin_brings_its_end() {
        place(after("Last line."))
        press(Qt.Key_Return)
        typeRaw("\\begin{ite")
        completesWith("itemize")
        press(Qt.Key_Return)
        verify(text().indexOf("\\begin{itemize}\n  \\item \n\\end{itemize}\n") >= 0, JSON.stringify(text().slice(-80)))
        cursorIs(at("\\begin{itemize}\n  \\item \n", "\\begin{itemize}\n  \\item ".length), "in its first item")
    }
    // SY-06, SY-11: references offer the labels, citations the .bib's keys.
    function test_references_and_citations_complete() {
        place(after("Last line."))
        typeRaw(" \\ref{")
        completesWith("sec:intro")
        press(Qt.Key_Escape)
        place(after("Last line."))
        typeRaw(" \\cite{")
        completesWith("knuth84")
        press(Qt.Key_Return)
        verify(text().indexOf("\\cite{knuth84}") >= 0, JSON.stringify(text().slice(-60)))
    }
    // ED-07: Enter in a list makes an item; on an empty one, the list ends.
    function test_enter_in_a_list() {
        place(after("\\item One"))
        inMarkup()
        press(Qt.Key_Return)
        verify(text().indexOf("  \\item One\n  \\item \n\\end{itemize}") >= 0, JSON.stringify(text()))
        press(Qt.Key_Return)
        verify(text().indexOf("  \\item One\n\\end{itemize}\n") >= 0, JSON.stringify(text()))
        cursorIs(after("\\item One\n\\end{itemize}\n"), "past the list")
    }
    // ED-24: \( types its \).
    function test_escaped_parentheses_pair() {
        place(after("Last line."))
        typeRaw(" \\(")
        verify(text().indexOf("Last line. \\(\\)") >= 0, JSON.stringify(text().slice(-40)))
        cursorIs(after("Last line. \\("), "between them")
    }
    // ED-20: F12 on a command goes to its \newcommand, on a reference to its \label.
    function test_f12_goes_to_definitions() {
        place(after("$\\R") - 1)
        keyClick(Qt.Key_F12)
        tryCompare(editor, "cursorPosition", at("\\R}{"), 3000, "to the \\newcommand")
        place(after("\\ref{sec") - 1)
        keyClick(Qt.Key_F12)
        tryCompare(editor, "cursorPosition", at("sec:intro}\nFirst"), 3000, "to the \\label")
    }
    // ED-22: on a label, the strip lists it and its references.
    function test_the_strip_lists_a_labels_references() {
        place(at("sec:intro}\nFirst") + 2)
        const strip = editor.navigation.references
        tryVerify(() => strip.opened, 3000, "on the label")
        compare(strip.places.length, 2, JSON.stringify(strip.places))
        verify(strip.places[0].definition)
        compare(strip.current, 0, "the cursor is on the label")
    }
    // NV-15: the palette's labels say what they mark.
    function test_the_palette_says_what_labels_mark() {
        press(Qt.Key_K, Qt.ControlModifier)
        const palette = win.paletteItem
        tryVerify(() => palette.visible, 2000)
        typeRaw("sec:intro")
        tryVerify(() => { palette.refresh(); return palette.results.some(r => r.text === "\\label{sec:intro}" && r.note === "Section: Intro") },
                  3000, JSON.stringify(palette.results))
        keyClick(Qt.Key_Escape)
    }
    // NV-16
    function test_the_top_bar_names_the_section() {
        const section = findChild(win, "cursorSection")
        place(after("Last line"))
        tryVerify(() => section.visible && section.text.indexOf("Methods") >= 0, 3000, section.text)
    }
    // ED-31: Alt+Down on a heading moves its section, never past the document's end.
    function test_alt_down_moves_a_section() {
        place(at("\\section{Intro}"))
        press(Qt.Key_Down, Qt.AltModifier)
        verify(at("\\section{Methods}") < at("\\section{Intro}"), "moved down")
        verify(at("\\section{Intro}") < at("\\end{document}"), "before the document's end")
        verify(at("\\begin{document}") < at("\\section{Methods}"))
    }
    // ED-25: a lemma the project defines; a theorem it does not, defined first.
    function test_insert_theorems() {
        place(after("First paragraph."))
        win.menuAction("insert-lemma")
        verify(text().indexOf("\\begin{lemma}\\label{lem:1}\n\n\\end{lemma}") >= 0, JSON.stringify(text()))
        cursorIs(after("\\begin{lemma}\\label{lem:1}\n"), "in its statement")
        win.menuAction("insert-theorem")
        verify(at("\\newtheorem{theorem}{Theorem}") < at("\\begin{document}"), "defined in the preamble")
        verify(text().indexOf("\\begin{theorem}\\label{thm:1}") >= 0)
    }
    // PR-18: an image is a figure, graphicx loaded.
    function test_a_figure_from_an_image() {
        place(after("Last line."))
        editor.insertFigure("images/plot.png")
        verify(text().indexOf("\\includegraphics[width=0.6\\linewidth]{images/plot.png}") >= 0, JSON.stringify(text()))
        verify(at("\\usepackage{graphicx}") < at("\\begin{document}"))
        cursorIs(after("\\caption{"), "in its caption")
    }
    // LY-13
    function test_the_documentation_is_latexs() {
        compare(findChild(win, "docsItem").text, "LaTeX documentation")
    }
}
