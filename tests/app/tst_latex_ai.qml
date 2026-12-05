import QtQuick
import QtTest
import Typstuff

// Phase 10 of docs/latex-plan.md: AI requests in a LaTeX document (AI-01…AI-12): \ai{…} and
// \aiconversation{…} inserted (typstuff.sty loaded, and written into the project), found,
// answered by a stand-in agent through typstuff's MCP server, drawn on the pages, and their card
// in the dock. Only in a build with LaTeX's engine (TYPSTUFF_LATEX).
AppCase {
    name: "LatexAi"

    readonly property string doc: "\\documentclass{article}\n\\begin{document}\nBefore after.\n\n\\end{document}\n"
    function ai() { return Workspace.ai }
    function request(kind) { return ai().requests.find(r => r.kind === kind) }

    function initTestCase() {
        if (!AppTest.hasLatexEngine())
            return
        launch()
        folder = AppTest.makeProject({ "main.tex": doc })
        verify(Workspace.openFolder(folder), "the project opens")
        tryVerify(() => preview.pageList.count > 0, 60000, "the pages: " + Workspace.compileStatus)
        openFile("main.tex")
        verify(AppTest.copyData("fake_agent.py", folder, ".agent/fake_agent.py"))
        Workspace.settings.aiTool = "custom"
        Workspace.settings.aiCommand = "python3 " + folder + "/.agent/fake_agent.py {mcp_config}"
    }
    function cleanupTestCase() {
        Workspace.settings.aiTool = "claude"
        Workspace.settings.aiCommand = ""
    }
    function init() {
        if (!AppTest.hasLatexEngine())
            skip("this build has no LaTeX engine")
        failOnWarning(/TypeError|ReferenceError/)
    }

    // A question inserted: \ai{…} at the cursor, the package loaded and written beside main.tex.
    function test_1_a_question_inserted() {
        toSource()
        place(after("Before "))
        win.menuAction("insert-ai")
        settle()
        typeRaw("say hello")
        verify(text().indexOf("Before \\ai{say hello}after.") >= 0, JSON.stringify(text()))
        verify(at("\\usepackage{typstuff}") < at("\\begin{document}"), "typstuff.sty loaded")
        verify(Workspace.files.includes("typstuff.sty"), "typstuff.sty in the project: " + JSON.stringify(Workspace.files))
        tryVerify(() => ai().requests.length === 1 && request("question").parts[0] === "say hello", 3000,
                  JSON.stringify(ai().requests))
        tryVerify(() => Workspace.compileStatus.startsWith("Compiled in") && Workspace.errorCount === 0, 20000,
                  Workspace.compileStatus + " " + JSON.stringify(Workspace.diagnostics))
    }
    // AI-02: sent, the agent's answer is written into the call.
    function test_2_answered_through_mcp() {
        ai().sendAll()
        tryVerify(() => text().indexOf("\\ai{say hello}{ANSWER: say hello}") >= 0, 20000,
                  "the answer: " + JSON.stringify(text()) + " " + ai().lastError)
        tryVerify(() => !ai().working, 10000)
        compare(request("question").status, "answered")
        tryVerify(() => Workspace.errorCount === 0, 20000, JSON.stringify(Workspace.diagnostics))
    }
    // A conversation, typeset on the page, and its card in the dock.
    function test_3_a_conversation_and_its_card() {
        place(after("after."))
        win.menuAction("insert-ai-conversation")
        settle()
        typeRaw("Why?")
        verify(text().indexOf("\\aiconversation{Why?}") >= 0, JSON.stringify(text()))
        tryCompare(ai().requests, "length", 2, 3000)
        tryVerify(() => Workspace.compileStatus.startsWith("Compiled in") && Workspace.errorCount === 0, 20000)
        tryVerify(() => Workspace.carets.caretAt("main.tex", at("Why?") + 1).exact === true, 5000,
                  "its question on the page")
        toPage()
        place(at("Why?") + 1)
        tryVerify(() => preview.pageCards.isOpen && preview.pageCards.kind === "ai", 3000, "its card: " + preview.pageCards.kind)
    }
}
