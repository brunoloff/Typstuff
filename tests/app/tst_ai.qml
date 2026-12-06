import QtQuick
import QtTest
import Typstuff

// AI-01…AI-12 (docs/ai.md): questions (badges) and conversations (typeset on the page) written
// in the text, sent to a tool (here a stand-in agent, tests/app/data/fake_agent.py, run as the
// custom command) that answers through typstuff's MCP server and its relay; followed up and
// removed; written, sent and followed up in the dock under the pages, with the edits a question
// asks for accepted there; the project's history,
// local or shared; the AI panel's conversation, messages sent from its box with their context,
// and the edits proposed there (marked in the source, accepted or rejected one by one or all at
// once, kept across a reopening); a run stopped; the selection and an error sent to the
// assistant.
AppCase {
    name: "Ai"

    readonly property string doc: "= Notes\n\nBefore #ai[say hello] after.\n\n#ai-conversation[Why?]\n"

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
    function card() { return preview.pageCards.cardContent }
    // A part of the card that shows, once it does.
    function shownInCard(name) {
        let item = null
        tryVerify(() => (item = findChild(card(), name)) !== null && item.visible, 3000, name + " shows in the card")
        return item
    }

    function test_1_requests_are_found_and_compile() {
        tryCompare(ai().requests, "length", 2, 3000)
        compare(request("question").status, "new")
        compare(request("question").parts[0], "say hello")
        compare(request("conversation").line, 5)
        tryCompare(Workspace, "errorCount", 0, 5000)
    }
    function test_2_sent_the_agent_answers_through_mcp() {
        ai().sendAll()
        tryVerify(() => text().indexOf("#ai([say hello], [ANSWER: say hello])") >= 0, 20000,
                  "the answer in the text: " + JSON.stringify(text()) + " " + ai().lastError)
        tryVerify(() => text().indexOf("#ai-conversation([Why?], [ANSWER: Why?])") >= 0, 5000, "the conversation's")
        tryVerify(() => !ai().working, 10000)
        compare(ai().lastError, "")
        compare(request("question").status, "answered")
        compare(request("conversation").status, "answered")
    }
    function test_3_followed_up_and_removed() {
        ai().refine(request("conversation").id, "Really?")
        tryVerify(() => text().indexOf("#ai-conversation([Why?], [ANSWER: Why?], [Really?], [ANSWER: Really?])") >= 0, 20000,
                  JSON.stringify(text()))
        tryVerify(() => !ai().working, 10000)
        ai().remove(request("question").id)
        tryVerify(() => text().indexOf("Before  after.") >= 0, 3000, JSON.stringify(text()))
        // Removing is an ordinary edit: undone.
        toSource()
        keyClick(Qt.Key_Z, Qt.ControlModifier)
        tryVerify(() => text().indexOf("#ai([say hello], [ANSWER: say hello])") >= 0, 3000, "undone: " + JSON.stringify(text()))
        tryVerify(() => request("question") !== undefined, 3000)
        ai().remove(request("question").id)
        tryVerify(() => text().indexOf("#ai(") < 0, 3000)
    }
    function test_5_history_is_the_projects_local_or_shared() {
        verify(AppTest.exists(folder, ".typstuff/ai/history.jsonl"))
        verify(ai().history.length > 3, JSON.stringify(ai().history.slice(0, 3)))
        verify(ai().history.some(h => h.event === "answered" && h.kind === "conversation"))
        compare(AppTest.readFile(folder, ".typstuff/ai/.gitignore"), "*\n", "local only by default")
        ai().historyShared = true
        verify(ai().historyShared)
        compare(AppTest.readFile(folder, ".typstuff/ai/.gitignore"), "session.json\nmcp.json\n")
        ai().historyShared = false
        compare(AppTest.readFile(folder, ".typstuff/ai/session.json").indexOf("fake-session") >= 0, true, "the tool's session kept")
    }
    // The conversation clicked on the page: its card, without the thread the page shows.
    function test_6_a_conversation_on_the_page_and_its_card() {
        toPage()
        place(0)
        tryVerify(() => caretOf(at("ANSWER: Really") + 2).page !== undefined, 5000, "the answer is on the page")
        clickPage(at("ANSWER: Really") + 2)
        tryVerify(() => preview.pageCards.isOpen, 3000, "the card")
        compare(card().conversation, true)
        compare(findChild(card(), "aiStatus").text, "· answered on the page")
        verify(!findChild(card(), "aiAnswers").visible, "the thread is on the page, not again in the card")
        verify(shownInCard("aiFollowUp"))
        // Removed from its card (and with it every "conversation", whose "sat" the later tests
        // would find).
        mouseClick(shownInCard("aiRemove"))
        tryVerify(() => text().indexOf("#ai-conversation") < 0, 3000, JSON.stringify(text()))
    }
    // A question's badge clicked on the pages: the dock shows it, its text to write and send.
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
        const prompt = shownInCard("aiPrompt")
        compare(prompt.text, "badge me")
        prompt.edit()
        keyClick(Qt.Key_A, Qt.ControlModifier)
        type("wave")
        keyClick(Qt.Key_Return)
        tryVerify(() => text().indexOf("#ai([wave], [ANSWER: wave])") >= 0, 20000, JSON.stringify(text()) + " " + ai().lastError)
        tryVerify(() => !ai().working, 10000)
        ai().remove(ai().requests.find(r => r.parts[0] === "wave").id)
        tryVerify(() => text().indexOf("wave") < 0, 3000)
    }
    // The toolbar's button for a question on the pages: written and sent in the dock, its
    // answers shown there, followed up there, and removed there.
    function test_6c_a_question_from_the_toolbar_asked_in_the_dock() {
        editor.replaceRange(text().length, text().length, "\nEnd \n")
        toPage()
        place(at("End ") + 4)
        mouseClick(toolbarButton("aiQuestionButton"))
        tryVerify(() => text().indexOf("End #ai[]") >= 0, 3000, JSON.stringify(text()))
        tryVerify(() => shownInCard("aiPrompt").editing, 3000, "the new question's box, to write in")
        type("Why")
        mouseClick(shownInCard("aiSend"))
        tryVerify(() => text().indexOf("#ai([Why], [ANSWER: Why])") >= 0, 20000, JSON.stringify(text()) + " " + ai().lastError)
        tryVerify(() => !ai().working, 10000)
        let answer = null
        tryVerify(() => (answer = findChild(card(), "aiAnswer")) !== null, 3000, "the answer in the card")
        compare(answer.text.trim(), "ANSWER: Why") // Markdown, as the card draws it
        shownInCard("aiFollowUp").edit()
        type("More")
        keyClick(Qt.Key_Return)
        tryVerify(() => text().indexOf("#ai([Why], [ANSWER: Why], [More], [ANSWER: More])") >= 0, 20000, JSON.stringify(text()))
        tryVerify(() => !ai().working, 10000)
        mouseClick(shownInCard("aiRemove"))
        tryVerify(() => text().indexOf("End \n") >= 0 && text().indexOf("[More]") < 0, 3000, JSON.stringify(text()))
    }
    // A question asking for a change: the edit proposed shows in its card, and accepted there.
    function test_6ca_a_question_asks_for_an_edit_accepted_in_its_card() {
        editor.replaceRange(text().length, text().length, "\nteh end \n")
        toPage()
        place(at("teh end ") + 8)
        mouseClick(toolbarButton("aiQuestionButton"))
        tryVerify(() => shownInCard("aiPrompt").editing, 3000, "the new question's box, to write in")
        type("fix the typo")
        keyClick(Qt.Key_Return)
        tryVerify(() => text().indexOf("[PROPOSED]") >= 0, 20000, JSON.stringify(text()) + " " + ai().lastError)
        tryVerify(() => !ai().working, 10000)
        compare(ai().edits.length, 1, "proposed, not applied")
        verify(text().indexOf("teh end") >= 0)
        const id = ai().requests.find(r => r.parts[0] === "fix the typo").id
        compare(ai().edits[0].request, id, "the request's")
        mouseClick(shownInCard("aiEditAccept"))
        tryVerify(() => text().indexOf("the end #ai([fix the typo], [PROPOSED])") >= 0, 3000, JSON.stringify(text()))
        compare(ai().edits.length, 0)
        mouseClick(shownInCard("aiRemove"))
        tryVerify(() => text().indexOf("fix the typo") < 0, 3000)
    }
    // The toolbar's button for a conversation: a block of its own, asked in the dock and
    // answered on the page.
    function test_6d_a_conversation_from_the_toolbar() {
        toPage()
        place(at("End ") + 2)
        mouseClick(toolbarButton("aiConversationButton"))
        tryVerify(() => text().indexOf("End \n\n#ai-conversation[]") >= 0, 3000, JSON.stringify(text()))
        tryVerify(() => shownInCard("aiPrompt").editing, 3000, "the new conversation's box, to write in")
        type("How long")
        keyClick(Qt.Key_Return)
        tryVerify(() => text().indexOf("#ai-conversation([How long], [ANSWER: How long])") >= 0, 20000, JSON.stringify(text()))
        tryVerify(() => !ai().working, 10000)
        tryVerify(() => caretOf(at("ANSWER: How long") + 2).page !== undefined, 5000, "the answer on the page")
        tryCompare(findChild(card(), "aiStatus"), "text", "· answered on the page", 3000)
        mouseClick(shownInCard("aiRemove"))
        tryVerify(() => text().indexOf("How long") < 0, 3000)
    }
    function toolbarButton(name) {
        const button = findChild(findChild(win.contentItem, "formatBar"), name) // the main window's
        verify(button && button.enabled, name)
        return button
    }

    // The AI panel.
    function aiPanel() { return win.sidePanelItem.aiPanel }
    // A permission's Allow or Deny clicked once it is placed: its delegate shows as soon as it
    // is made, but its layouts place it at their next polish (a frame later, a while under
    // load), and a click before that went to where it was not yet. The permission is then
    // answered, or the run waits on it for good.
    function answerPermission(button) {
        tryVerify(() => {
            for (let p = button; p; p = p.parent)
                if (isPolishScheduled(p))
                    return false
            return button.width > 0 && button.height > 0
        }, 3000, button.objectName + " placed")
        const asked = ai().permissions.length
        mouseClick(button)
        tryVerify(() => ai().permissions.length === asked - 1, 3000, button.objectName + " answered the permission")
    }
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
        compare(ai().thread[ai().thread.length - 1].event, "removed", "the latest: test 6d's Remove")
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
    // What the agent asks permission for (as Claude Code does through typstuff's approve tool):
    // shown in the panel with Allow and Deny, the run waiting for the answer; the history says
    // what was decided.
    function test_9fa_permission_asked_allowed_then_denied() {
        const outside = folder + "/../paper/01.intro.tex"
        typeInBox("may I read " + outside)
        let allow = null
        tryVerify(() => (allow = findChild(aiPanel(), "aiAllow")) !== null && allow.visible, 10000, "asked in the panel")
        compare(findChild(aiPanel(), "aiPermissionText").text, "Read ../paper/01.intro.tex")
        verify(ai().working, "the run waits for the answer")
        answerPermission(allow)
        tryVerify(() => !ai().working, 10000)
        compare(lastOf("answered", "chat").text, "PERMISSION: allow")
        compare(lastOf("allowed", "permission").text, "Read ../paper/01.intro.tex")
        compare(ai().permissions.length, 0)

        typeInBox("may I read /etc/hostname")
        let deny = null
        tryVerify(() => (deny = findChild(aiPanel(), "aiDeny")) !== null && deny.visible, 10000)
        answerPermission(deny)
        tryVerify(() => !ai().working, 10000)
        compare(lastOf("answered", "chat").text, "PERMISSION: deny")
        verify(lastOf("denied", "permission") !== undefined)
    }
    // Asked while the AI panel is closed: the AI button's popover opens with it.
    function test_9fb_permission_asked_with_the_panel_closed() {
        const popover = findChild(win, "aiPopover")
        win.showPanel("files")
        try {
            Workspace.ai.ask("may I read /etc/hosts", "main.typ", 0, "")
            tryVerify(() => popover.visible, 10000, "the popover opens")
            let deny = null
            tryVerify(() => (deny = findChild(popover.contentItem, "aiDeny")) !== null && deny.visible, 3000)
            answerPermission(deny)
            tryVerify(() => !ai().working, 10000)
        } finally {
            popover.close()
            if (ai().working) // a run left waiting would hold up the tests after this one
                ai().stop()
            win.showPanel("ai")
        }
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
