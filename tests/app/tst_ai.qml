import QtQuick
import QtTest
import Typstuff

// AI-01…AI-11 (docs/ai.md): requests written in the text, sent to a tool (here a stand-in
// agent, tests/app/data/fake_agent.py, run as the custom command) that answers through
// typstuff's MCP server and its relay; proposals accepted, rejected, refined; questions
// answered and followed up; the project's history, local or shared; the AI panel's
// conversation, messages sent from its box with their context, and the edits proposed there
// (marked in the source, accepted or rejected one by one or all at once, kept across a
// reopening); a run stopped; the selection and an error sent to the assistant.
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
        verify(AppTest.exists(folder, ".typstuff/ai/history.jsonl"))
        verify(ai().history.length > 3, JSON.stringify(ai().history.slice(0, 3)))
        verify(ai().history.some(h => h.event === "accepted"))
        compare(AppTest.readFile(folder, ".typstuff/ai/.gitignore"), "*\n", "local only by default")
        ai().historyShared = true
        verify(ai().historyShared)
        compare(AppTest.readFile(folder, ".typstuff/ai/.gitignore"), "session.json\nmcp.json\n")
        ai().historyShared = false
        compare(AppTest.readFile(folder, ".typstuff/ai/session.json").indexOf("fake-session") >= 0, true, "the tool's session kept")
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

    // A request's badge clicked on the pages: the dock shows it, its text to write.
    function test_6b_a_badge_clicked_shows_the_request_in_the_dock() {
        editor.replaceRange(text().length, text().length, "\nClick #ai[badge me] here.\n")
        tryVerify(() => ai().requests.some(r => r.parts[0] === "badge me"), 3000)
        toPage()
        place(0)
        tryVerify(() => caretOf(at(" here") + 1).page !== undefined, 5000, "compiled")
        const before = caretOf(at("Click") + 5), after = caretOf(at(" here") + 1)
        verify(after.x - before.x < 25, "a badge, not the request's text: " + (after.x - before.x) + " pt")
        clickPagePoint(before.page, (before.x + after.x) / 2, before.top + before.height / 2)
        verify(cursor() > at("#ai[badge") && cursor() < at(" here"), "the cursor in the request: " + cursor())
        tryVerify(() => preview.pageCards.isOpen, 3000, "the card")
        let prompt = null
        tryVerify(() => (prompt = findChild(preview.pageCards.cardContent, "aiPrompt")) !== null && prompt.visible, 3000)
        compare(prompt.text, "badge me")
        prompt.edit()
        keyClick(Qt.Key_A, Qt.ControlModifier)
        type("wave")
        keyClick(Qt.Key_Return)
        tryVerify(() => text().indexOf("#ai([wave], [FILLED: wave])") >= 0, 20000, JSON.stringify(text()) + " " + ai().lastError)
        tryVerify(() => !ai().working, 10000)
        ai().remove(ai().requests.find(r => r.parts[0] === "wave").id)
        tryVerify(() => text().indexOf("wave") < 0, 3000)
    }
    // A question added from the toolbar on the pages: written and sent in the dock, its answers
    // shown there, and followed up there.
    function test_6c_a_question_from_the_toolbar_asked_in_the_dock() {
        editor.replaceRange(text().length, text().length, "\nEnd \n")
        toPage()
        place(at("End ") + 4)
        const button = findChild(findChild(win.contentItem, "formatBar"), "aiQuestionButton") // the main window's
        verify(button.enabled, "the toolbar's question button")
        mouseClick(button)
        tryVerify(() => text().indexOf("End #ai-question[]") >= 0, 3000, JSON.stringify(text()))
        let prompt = null
        tryVerify(() => (prompt = findChild(preview.pageCards.cardContent, "aiPrompt")) !== null
                        && prompt.visible && prompt.editing, 3000, "the new request's box, to write in")
        type("Why")
        mouseClick(findChild(preview.pageCards.cardContent, "aiSend"))
        tryVerify(() => text().indexOf("#ai-question([Why], [ANSWER: Why])") >= 0, 20000, JSON.stringify(text()) + " " + ai().lastError)
        tryVerify(() => !ai().working, 10000)
        let answer = null
        tryVerify(() => (answer = findChild(preview.pageCards.cardContent, "aiAnswer")) !== null, 3000, "the answer in the card")
        compare(answer.text, "ANSWER: Why")
        let follow = null
        tryVerify(() => (follow = findChild(preview.pageCards.cardContent, "aiRefine")) !== null && follow.visible, 3000,
                  "the box to follow up")
        follow.edit()
        type("More")
        keyClick(Qt.Key_Return)
        tryVerify(() => text().indexOf("#ai-question([Why], [ANSWER: Why], [More], [ANSWER: More])") >= 0, 20000, JSON.stringify(text()))
        tryVerify(() => !ai().working, 10000)
        ai().remove(request("question").id)
        tryVerify(() => text().indexOf("#ai-question") < 0, 3000)
    }

    // The AI panel.
    function aiPanel() { return win.sidePanelItem.aiPanel }
    function lastOf(event, kind) {
        const thread = ai().thread
        for (let i = thread.length - 1; i >= 0; --i)
            if (thread[i].event === event && thread[i].kind === kind)
                return thread[i]
        return undefined
    }
    // Asks through the box, as a person would, and waits for the run to end.
    function typeInBox(message) {
        mouseClick(aiPanel().askField)
        for (const ch of message)
            keyClick(ch === " " ? Qt.Key_Space : ch)
        keyClick(Qt.Key_Return)
        compare(aiPanel().askField.text, "", "the box is emptied once sent")
    }
    function askInBox(message) {
        typeInBox(message)
        tryVerify(() => lastOf("sent", "chat") && lastOf("sent", "chat").request === message, 3000)
        tryVerify(() => !ai().working, 20000, "the run ends: " + ai().lastError)
    }
    // A pending edit's card in the thread, and its button.
    function editButton(id, name) {
        const index = ai().thread.findIndex(e => e.kind === "edit" && e.event === "proposed" && e.id === id)
        verify(index >= 0, "the edit is in the thread")
        aiPanel().threadView.positionViewAtIndex(index, ListView.Contain)
        let item = null
        tryVerify(() => (item = aiPanel().threadView.itemAtIndex(index)) !== null, 3000)
        const button = findChild(item, name)
        tryVerify(() => button.visible, 3000, name + " shows while the edit waits")
        return button
    }

    function test_7_the_panel_shows_the_thread_and_the_requests() {
        win.railChosen("ai")
        tryVerify(() => aiPanel().visible, 3000)
        tryCompare(aiPanel().threadView, "count", ai().thread.length, 3000)
        verify(ai().thread.length > 3)
        verify(ai().thread[0].time <= ai().thread[ai().thread.length - 1].time, "oldest first")
        compare(ai().thread[ai().thread.length - 1].event, "removed", "the latest: test 6c's Remove")
    }
    // Claude Code's model, Sonnet unless chosen: picked in the AI popover, named in the panel.
    function test_7b_the_model_is_chosen_in_the_popover() {
        Workspace.settings.aiTool = "claude"
        const popover = findChild(win, "aiPopover")
        try {
            compare(Workspace.settings.aiModel, "sonnet", "Sonnet by default")
            win.showPanel("ai")
            const name = findChild(aiPanel(), "aiToolName")
            tryCompare(name, "text", "Claude Code · Sonnet", 3000)
            popover.x = 200
            popover.y = 60
            popover.open()
            tryVerify(() => popover.opened, 3000)
            const choice = findChild(popover.contentItem, "aiModelChoice")
            verify(choice && choice.visible, "the model's row, for Claude Code")
            compare(choice.current, 0)
            const option = label => choice.children.find(c => c.modelData === label)
            mouseClick(option("Opus"))
            compare(Workspace.settings.aiModel, "opus")
            tryCompare(name, "text", "Claude Code · Opus", 3000)
            mouseClick(option("Default")) // Claude Code's own
            compare(Workspace.settings.aiModel, "")
            compare(name.text, "Claude Code")
            Workspace.settings.aiTool = "custom"
            tryVerify(() => !choice.visible, 3000, "a custom command chooses its own")
            compare(name.text, "Custom command")
        } finally {
            popover.close()
            Workspace.settings.aiTool = "custom"
            Workspace.settings.aiModel = "sonnet"
        }
    }
    function test_8_the_box_sends_the_message_with_its_context() {
        editor.replaceRange(text().length, text().length, "\nThe cat sat. The cat ran.\n")
        tryVerify(() => text().indexOf("The cat ran.") >= 0, 3000)
        const line = Workspace.lineOf(editor.path, at("The cat sat."))
        area.select(at("sat"), after("sat"))
        askInBox("hello there")
        compare(ai().lastError, "")
        compare(lastOf("sent", "chat").selection, "sat")
        compare(lastOf("answered", "chat").text, "REPLY: hello there (main.typ:" + line + ", selection: sat)")
        tryCompare(aiPanel().threadView, "count", ai().thread.length, 3000)
    }
    function test_9a_a_proposed_edit_accepted_then_undone() {
        askInBox("replace sat with stood")
        compare(ai().edits.length, 1, "proposed, not applied: " + JSON.stringify(lastOf("answered", "chat")))
        verify(text().indexOf("The cat sat.") >= 0)
        const edit = ai().edits[0]
        compare(edit.oldText, "sat")
        compare(edit.newText, "stood")
        mouseClick(editButton(edit.id, "aiEditAccept"))
        tryVerify(() => text().indexOf("The cat stood. The cat ran.") >= 0, 3000, JSON.stringify(text()))
        compare(ai().edits.length, 0)
        compare(lastOf("accepted", "edit").id, edit.id)
        // An ordinary edit: undone with Ctrl+Z.
        toSource()
        keyClick(Qt.Key_Z, Qt.ControlModifier)
        tryVerify(() => text().indexOf("The cat sat. The cat ran.") >= 0, 3000, "undone: " + JSON.stringify(text()))
    }
    function test_9b_a_proposed_edit_rejected() {
        askInBox("replace ran with flew")
        compare(ai().edits.length, 1)
        const edit = ai().edits[0]
        mouseClick(editButton(edit.id, "aiEditReject"))
        tryCompare(ai().edits, "length", 0, 3000)
        verify(text().indexOf("The cat ran.") >= 0, "the text is unchanged")
        compare(lastOf("rejected", "edit").id, edit.id)
    }
    function test_9c_old_text_must_occur_once() {
        askInBox("replace The cat with A dog")
        compare(ai().edits.length, 0, "refused")
        verify(lastOf("answered", "chat").text.indexOf("old_text occurs 2 times in main.typ") >= 0,
               lastOf("answered", "chat").text)
        verify(text().indexOf("The cat sat. The cat ran.") >= 0)
    }
    function test_9d_edits_marked_in_the_source_then_all_accepted() {
        askInBox("replace sat with stood and ran with flew and Notes with Jottings")
        compare(ai().edits.length, 3, JSON.stringify(lastOf("answered", "chat")))
        tryVerify(() => editor.aiEditMarks.ranges.length === 3, 3000, "marked in the source")
        verify(findChild(editor, "aiEditMark") !== null)
        toSource()
        place(at("sat") + 1)
        const card = findChild(editor, "aiEditCard")
        tryVerify(() => card.visible, 3000, "the cursor in one: its card")
        mouseClick(findChild(card.contentItem, "aiEditAccept"))
        tryVerify(() => text().indexOf("The cat stood. The cat ran.") >= 0, 3000, JSON.stringify(text()))
        tryVerify(() => !card.visible, 3000)
        compare(ai().edits.length, 2)
        const all = findChild(aiPanel(), "aiAcceptAll")
        tryVerify(() => all.visible, 3000, "Accept all for several")
        mouseClick(all)
        tryVerify(() => text().indexOf("The cat stood. The cat flew.") >= 0 && text().indexOf("= Jottings") >= 0, 3000,
                  JSON.stringify(text()))
        compare(ai().edits.length, 0)
    }
    function test_9f_a_run_stopped() {
        typeInBox("wait")
        tryVerify(() => ai().working, 3000)
        const stop = findChild(aiPanel(), "aiStop")
        tryVerify(() => stop && stop.visible, 3000, "Stop while it works")
        mouseClick(stop)
        tryVerify(() => !ai().working, 5000)
        compare(ai().lastError, "", "stopping is not an error")
        compare(ai().thread[ai().thread.length - 1].event, "stopped")
    }
    function test_9g_the_selection_and_an_error_sent_to_the_assistant() {
        toSource()
        area.select(at("cat"), after("cat"))
        keyClick(Qt.Key_A, Qt.ControlModifier | Qt.ShiftModifier)
        tryVerify(() => aiPanel().askField.editing, 3000, "Ctrl+Shift+A: the box")
        askInBox("what is it")
        compare(lastOf("answered", "chat").text.indexOf("REPLY: what is it (main.typ:"), 0)
        verify(lastOf("answered", "chat").text.indexOf("selection: cat)") > 0, lastOf("answered", "chat").text)
        // The right button's AI assistant menu: Improve the writing, with the selection.
        toSource()
        area.select(at("cat"), after("cat"))
        let menu = null
        for (let i = 0; i < editor.contextMenu.count; ++i)
            if (editor.contextMenu.itemAt(i).subMenu)
                menu = editor.contextMenu.itemAt(i).subMenu
        verify(menu !== null && menu.objectName === "aiMenu", "the AI assistant submenu")
        compare(menu.itemAt(0).objectName, "aiImprove")
        menu.itemAt(0).triggered()
        tryVerify(() => lastOf("sent", "chat").request.indexOf("Improve the writing") === 0, 3000)
        tryVerify(() => !ai().working, 20000)
        verify(lastOf("answered", "chat").text.indexOf("selection: cat)") > 0, lastOf("answered", "chat").text)
        // An error's card: Ask AI to fix, with the error's text as the selection.
        editor.replaceRange(text().length, text().length, "\n#unknownfn()\n")
        tryVerify(() => Workspace.errorCount > 0, 5000, "an error: " + JSON.stringify(text()) + " " + Workspace.compileStatus)
        toSource()
        place(at("unknownfn") + 2)
        const card = findChild(editor, "errorCard")
        tryVerify(() => card.visible, 3000)
        mouseClick(findChild(card.contentItem, "aiFix"))
        tryVerify(() => lastOf("sent", "chat").request.indexOf("Fix this error: ") === 0, 3000)
        tryVerify(() => !ai().working, 20000)
        verify(lastOf("answered", "chat").text.indexOf("selection: unknownfn)") > 0, lastOf("answered", "chat").text)
        editor.replaceRange(at("\n#unknownfn()"), after("#unknownfn()"), "")
        tryCompare(Workspace, "errorCount", 0, 5000)
    }
    // Last: the project opened again is its files as they are on the disk.
    function test_9z_edits_wait_across_a_reopening_then_all_rejected() {
        askInBox("replace stood with sat and flew with ran")
        compare(ai().edits.length, 2)
        verify(Workspace.openFolder(folder), "the project opens again")
        tryVerify(() => editor.path === "main.typ" && area.length > 0, 5000)
        tryCompare(ai().edits, "length", 2, 3000)
        win.showPanel("ai")
        const all = findChild(aiPanel(), "aiRejectAll")
        tryVerify(() => all.visible, 3000)
        mouseClick(all)
        tryVerify(() => ai().edits.length === 0, 3000)
        compare(lastOf("rejected", "edit").path, "main.typ")
    }
}
