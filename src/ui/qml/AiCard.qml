pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Typstuff

// An AI request at the cursor on the pages, where its badge was clicked (docs/ai.md): its text,
// written and sent here (Enter or Send); the assistant's answers under it; and what to do with
// them: a fill-in's proposal Accepted (it replaces the request) or Rejected (it goes, the request
// stays); Remove the whole request; a box to refine the proposal or follow up a question.
ColumnLayout {
    id: card
    required property var host
    readonly property var editor: host.editor
    // Read from the list (as requestAt), so that a request just written shows once it is known.
    readonly property var request: Workspace.ai.requests.find(r => r.path === editor.path && r.start <= editor.cursorPosition
                                                                   && editor.cursorPosition <= r.end) ?? ({})
    readonly property bool known: request.id !== undefined
    readonly property bool fill: request.kind === "fill"
    readonly property string status: request.status || ""
    readonly property bool asking: status === "new" // written here, not sent yet
    readonly property var answers: known ? request.parts.slice(1) : []
    spacing: 6

    // The request's own text into the box when another request is shown; an empty one (just
    // inserted) is to be written at once.
    // (Read from the request itself: the properties made from it may not follow it yet.)
    function shown() {
        if (request.id === undefined || prompt.editing)
            return
        prompt.text = request.parts[0]
        if (request.status === "new" && prompt.text === "")
            Qt.callLater(prompt.edit) // once it shows
    }
    onRequestChanged: shown()
    Component.onCompleted: shown()
    // A part of the thread as the card says it: the assistant's, or ours (a refinement, a follow-up).
    function speaker(index) {
        if (fill)
            return index === 0 ? "Proposal" : "Change asked"
        return index % 2 === 0 ? "AI" : "You"
    }
    // The request written as the box has it, then sent.
    function send() {
        const id = Workspace.ai.setPrompt(request.id, prompt.text)
        if (id === "" || prompt.text.trim() === "")
            return
        Workspace.ai.send(id)
        hold(id)
    }
    // A refinement or a follow-up, sent.
    function follow() {
        if (followBox.text.trim() === "")
            return
        const id = request.id
        Workspace.ai.refine(id, followBox.text)
        followBox.text = ""
        hold(id)
    }
    // The cursor in the request's name (`#a|i`), so that it stays in the request (and its
    // answers show here) while the assistant writes them into the call: the text after the name
    // is replaced, which would move a cursor inside it past the call; right after the `#`, an
    // edit would ask for completions as typing `#` does.
    function hold(id) {
        const sent = Workspace.ai.requests.find(r => r.id === id)
        if (sent)
            editor.setCursor(sent.start + 2)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Icon { name: card.fill ? "sparkles" : "help"; size: 15; color: "#534AB7" }
        UiText {
            Layout.fillWidth: true
            text: !card.known ? "AI request"
                : card.status === "working" ? (Workspace.ai.working ? "The assistant is working on it…" : "Sent")
                : card.status === "proposed" ? "A proposal"
                : card.status === "answered" ? "Answered"
                : card.fill ? "Ask the assistant to write here" : "Ask the assistant a question"
            color: Theme.muted
            font.pixelSize: Theme.small
            elide: Text.ElideRight
        }
    }
    AiAskBox {
        id: prompt
        objectName: "aiPrompt"
        visible: card.known && card.asking
        Layout.fillWidth: true
        placeholderText: card.fill ? "What should be written here…" : "Your question…"
        onSubmitted: card.send()
    }
    UiText {
        objectName: "aiPromptShown"
        visible: card.known && !card.asking
        Layout.fillWidth: true
        text: card.known ? card.request.parts[0] : ""
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        maximumLineCount: 3
    }
    AiCardAnswers {
        objectName: "aiAnswers"
        visible: card.answers.length > 0
        Layout.fillWidth: true
        answers: card.answers
        speaker: card.speaker
    }
    UiText {
        visible: Workspace.ai.lastError !== "" && card.status !== "proposed"
        Layout.fillWidth: true
        text: Workspace.ai.lastError
        color: Theme.dangerText
        font.pixelSize: Theme.small
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    AiAskBox {
        id: followBox
        objectName: "aiRefine"
        visible: card.status === "proposed" || card.status === "answered"
        Layout.fillWidth: true
        placeholderText: card.fill ? "Change it: warmer, shorter, in Portuguese…" : "Ask a follow-up…"
        onSubmitted: card.follow()
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        PButton {
            objectName: "aiSend"
            visible: card.known && (card.asking || followBox.visible)
            enabled: (card.asking ? prompt.text : followBox.text).trim() !== ""
            variant: card.asking ? "primary" : "outline"
            iconName: "send"
            text: "Send"
            onClicked: card.asking ? card.send() : card.follow()
        }
        PButton {
            objectName: "aiAccept"
            visible: card.status === "proposed"
            variant: "primary"
            text: "Accept"
            onClicked: { Workspace.ai.accept(card.request.id); card.host.done() }
        }
        PButton {
            objectName: "aiReject"
            visible: card.status === "proposed"
            text: "Reject"
            onClicked: Workspace.ai.reject(card.request.id)
        }
        Item { Layout.fillWidth: true }
        PButton {
            visible: card.known
            variant: "ghost"
            iconName: "trash"
            text: "Remove"
            onClicked: { Workspace.ai.remove(card.request.id); card.host.done() }
        }
    }
}
