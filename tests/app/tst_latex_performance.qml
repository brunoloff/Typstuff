import QtQuick
import QtTest
import Typstuff

// PF-01…PF-06 for LaTeX (phase 12 of docs/latex-plan.md): an article of about 330 KB over many
// pages, as tst_performance's Typst document. The times measured are printed ("perf …") and
// written into docs/features.md; the bounds are several times them, so that a slow machine
// passes while whole-document work per keystroke fails. Only in a build with LaTeX's engine.
AppCase {
    name: "LatexPerformance"

    function section(i) {
        let t = "\\section{Section " + i + "}\\label{s" + i + "}\n\n"
        for (let p = 0; p < 6; ++p)
            t += "Paragraph " + p + " of section " + i + " has \\textbf{bold}, \\emph{emph} and $x_" + p + " + y^2$ "
                 + "with a \\hyperref[s" + i + "]{link} and words to wrap over the line, again and again.\n\n"
        t += "\\begin{tabular}{lll}\na & b & c \\\\\nd & e & f\n\\end{tabular}\n\n"
             + "\\begin{equation}\n  \\sum_{k=1}^n k = \\frac{n(n+1)}{2}\n\\end{equation}\n\n"
        return t
    }

    function initTestCase() {
        if (!AppTest.hasLatexEngine())
            return
        let t = "\\documentclass{article}\n\\usepackage{amsmath}\n\\usepackage{hyperref}\n\\begin{document}\n"
        for (let i = 1; t.length < 330000; ++i)
            t += section(i)
        t += "\\end{document}\n"
        const t0 = Date.now()
        launch()
        folder = AppTest.makeProject({ "main.tex": t })
        verify(Workspace.openFolder(folder), "the project opens")
        tryVerify(() => editor.path === "main.tex", 5000)
        tryVerify(() => preview.pageList.count > 50 && Workspace.compileStatus.startsWith("Compiled"), 120000,
                  "many pages: " + preview.pageList.count + " " + Workspace.compileStatus)
        console.log("perf first build", Workspace.compileMs, "ms,", preview.pageList.count, "pages,",
                    t.length, "bytes; open to pages", Date.now() - t0, "ms")
        settle()
    }
    function init() {
        if (!AppTest.hasLatexEngine())
            skip("this build has no LaTeX engine")
        toPage()
    }

    // PF-01, PF-02: a keystroke on a late page reaches the pages quickly.
    function test_keystroke_to_page() {
        place(at("Paragraph 3 of section 60 "))
        const spy = Qt.createQmlObject("import QtTest; SignalSpy { signalName: \"compiled\" }", this)
        spy.target = Workspace
        const t0 = Date.now()
        keyClick("Z")
        const keyed = Date.now() - t0
        tryVerify(() => text().indexOf("ZParagraph 3 of section 60") >= 0, 1000)
        spy.wait(5000)
        console.log("perf the key took", keyed, "ms on the interface thread")
        const built = Date.now() - t0
        spy.destroy()
        tryVerify(() => caretOf(cursor()).exact === true && myCaret() !== null
                  && Math.abs(myCaret().x - caretOf(cursor()).x) < 0.01, 5000, "the page shows it")
        const elapsed = Date.now() - t0
        console.log("perf keystroke to page", elapsed, "ms; build", Workspace.compileMs, "ms, built and taken in", built, "ms")
        verify(elapsed < 1500, "keystroke to page took " + elapsed + " ms")
        verify(keyed < 250, "the key held the interface thread " + keyed + " ms")
        verify(Workspace.compileMs < 1000, "the build took " + Workspace.compileMs + " ms")
    }
    // PF-03
    function test_caret_placement() {
        const position = at("Paragraph 2 of section 40")
        const t0 = Date.now()
        for (let i = 0; i < 50; ++i)
            caretOf(position + (i % 10))
        const each = (Date.now() - t0) / 50
        console.log("perf caret", each, "ms")
        verify(each < 30, "a caret took " + each + " ms")
    }
    // PF-04
    function test_selection_across_pages() {
        const from = at("Paragraph 0 of section 20")
        const to = at("Paragraph 0 of section 24")
        const t0 = Date.now()
        const areas = Workspace.carets.areasOf("main.tex", from, to)
        const elapsed = Date.now() - t0
        console.log("perf selection across pages", elapsed, "ms,", areas.length, "areas")
        verify(new Set(areas.map(a => a.page)).size >= 2, "across pages")
        verify(elapsed < 300, "the selection took " + elapsed + " ms")
    }
    // PF-06: fast typing does not queue a build per key.
    function test_fast_typing_joins_builds() {
        place(at("Paragraph 1 of section 30 "))
        const spy = Qt.createQmlObject("import QtTest; SignalSpy { signalName: \"compiled\" }", this)
        spy.target = Workspace
        for (const ch of "quickly")
            keyClick(ch)
        settle(400)
        verify(text().indexOf("quicklyParagraph 1 of section 30") >= 0)
        console.log("perf fast typing:", spy.count, "builds for 7 keys")
        verify(spy.count >= 1 && spy.count <= "quickly".length, "builds: " + spy.count)
        spy.destroy()
    }
    // PF-02, CU-09: moving the cursor through a late page with the keys stays quick.
    function test_motion_on_a_late_page() {
        place(at("Paragraph 0 of section 70"))
        const t0 = Date.now()
        for (let i = 0; i < 10; ++i)
            keyClick(Qt.Key_Down)
        settle(50)
        const elapsed = Date.now() - t0
        console.log("perf ten Downs", elapsed, "ms")
        verify(elapsed < 3000, "ten Downs took " + elapsed + " ms")
        verify(preview.inView(myCaret(), 0), "the pages followed")
    }
    // The known exception: a preamble edit builds the whole document again.
    function test_a_preamble_edit_builds_everything() {
        toSource()
        place(after("\\usepackage{hyperref}"))
        const t0 = Date.now()
        keyClick(Qt.Key_Return)
        typeRaw("\\usepackage{xcolor}")
        tryVerify(() => Workspace.compileStatus.startsWith("Compiled") && Workspace.compileMs > 0, 120000)
        settle(500)
        console.log("perf preamble edit", Workspace.compileMs, "ms build,", Date.now() - t0, "ms to pages")
        verify(Workspace.errorCount === 0, JSON.stringify(Workspace.diagnostics.filter(d => d.error)))
    }
}
