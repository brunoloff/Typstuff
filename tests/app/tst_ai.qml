import QtQuick
import QtTest
import PeerType

// AI-01…AI-05 (docs/ai.md): requests written in the text, sent to a tool (here a stand-in
// agent, tests/app/data/fake_agent.py, run as the custom command) that answers through
// PeerType's MCP server and its relay; proposals accepted, rejected, refined; questions
// answered and followed up; the project's history, local or shared.
AppCase {
    name: "Ai"

    readonly property string doc: "= Notes\n\nBefore #ai[say hello] after.\n\n#ai-question[Why?]\n"

    function initTestCase() {
        openProject({ "main.typ": doc }, "main.typ")
        verify(AppTest.copyData("fake_agent.py", folder, ".agent/fake_agent.py"))
        Workspace.settings.aiTool = "custom"
        Workspace.settings.aiCommand = "python3 " + folder + "/.agent/fake_agent.py {mcp_config}"
    }
    function cleanupTestCase() {
        Workspace.settings.aiTool = "claude"
        Workspace.settings.aiCommand = ""
    }
    function init() { failOnWarning(/TypeError|ReferenceError/) }
    function ai() { return Workspace.ai }
    function request(kind) { return ai().requests.find(r => r.kind === kind) }

    function test_1_requests_are_found_and_compile() {
        tryCompare(ai().requests, "length", 2, 3000)
        compare(request("fill").status, "new")
        compare(request("fill").parts[0], "say hello")
        compare(request("question").line, 5)
        tryCompare(Workspace, "errorCount", 0, 5000)
    }
    function test_2_sent_the_agent_answers_through_mcp() {
        ai().sendAll()
        tryVerify(() => text().indexOf("#ai([say hello], [FILLED: say hello])") >= 0, 20000,
                  "the proposal in the text: " + JSON.stringify(text()) + " " + ai().lastError)
        tryVerify(() => text().indexOf("#ai-question([Why?], [ANSWER: Why?])") >= 0, 5000, "the answer")
        tryVerify(() => !ai().working, 10000)
        compare(ai().lastError, "")
        compare(request("fill").status, "proposed")
        compare(request("question").status, "answered")
    }
    function test_3_refined_then_accepted() {
        ai().refine(request("fill").id, "warmer")
        tryVerify(() => text().indexOf("#ai([say hello], [FILLED: say hello (warmer)])") >= 0, 20000,
                  "the new proposal knows the old one and the change: " + JSON.stringify(text()))
        tryVerify(() => !ai().working, 10000)
        ai().accept(request("fill").id)
        tryVerify(() => text().indexOf("Before FILLED: say hello (warmer) after.") >= 0, 3000, JSON.stringify(text()))
        // Accepting is an ordinary edit: undone, and done again.
        toSource()
        keyClick(Qt.Key_Z, Qt.ControlModifier)
        tryVerify(() => text().indexOf("#ai([say hello], [FILLED: say hello (warmer)])") >= 0, 3000, "undone: " + JSON.stringify(text()))
        keyClick(Qt.Key_Z, Qt.ControlModifier | Qt.ShiftModifier)
        tryVerify(() => text().indexOf("Before FILLED: say hello (warmer) after.") >= 0, 3000, "redone: " + JSON.stringify(text()))
    }
    function test_4_questions_follow_up_reject_and_remove() {
        ai().refine(request("question").id, "Really?")
        tryVerify(() => text().indexOf("#ai-question([Why?], [ANSWER: Why?], [Really?], [ANSWER: Really?])") >= 0, 20000,
                  JSON.stringify(text()))
        tryVerify(() => !ai().working, 10000)
        ai().remove(request("question").id)
        tryVerify(() => text().indexOf("#ai-question") < 0, 3000)
        editor.replaceRange(text().length, text().length, "\n#ai([a], [b])\n")
        tryVerify(() => request("fill") !== undefined, 3000)
        ai().reject(request("fill").id)
        tryVerify(() => text().indexOf("#ai[a]") >= 0 && text().indexOf("[b]") < 0, 3000, JSON.stringify(text()))
    }
    function test_5_history_is_the_projects_local_or_shared() {
        verify(AppTest.exists(folder, ".peertype/ai/history.jsonl"))
        verify(ai().history.length > 3, JSON.stringify(ai().history.slice(0, 3)))
        verify(ai().history.some(h => h.event === "accepted"))
        compare(AppTest.readFile(folder, ".peertype/ai/.gitignore"), "*\n", "local only by default")
        ai().historyShared = true
        verify(ai().historyShared)
        compare(AppTest.readFile(folder, ".peertype/ai/.gitignore"), "session.json\nmcp.json\n")
        ai().historyShared = false
        compare(AppTest.readFile(folder, ".peertype/ai/session.json").indexOf("fake-session") >= 0, true, "the tool's session kept")
    }
    function test_6_the_card_on_the_pages() {
        editor.replaceRange(text().length, text().length, "\n#ai([c], [d])\n")
        tryVerify(() => ai().requests.some(r => r.parts[0] === "c"), 3000)
        toPage()
        place(at("#ai([c]") + 6)
        tryVerify(() => preview.pageCards.isOpen, 3000, "the card")
        const accept = findChild(preview.pageCards.cardContent, "aiAccept")
        verify(accept && accept.visible, "Accept for a proposal")
        mouseClick(accept)
        tryVerify(() => text().indexOf("#ai([c]") < 0 && text().indexOf("\nd\n") >= 0, 3000, JSON.stringify(text()))
    }
}
