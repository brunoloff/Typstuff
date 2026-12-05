pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Typstuff

// An AI request at the cursor on the pages, where its badge or conversation was clicked
// (docs/ai.md): a question not sent yet, written here and sent (Enter or Send); once sent, its
// thread (a conversation's is on the page itself), the edits it asked for (Accept, Reject) and
// a box for the next question; Remove.
ColumnLayout {
    id: card
    required property var host
    readonly property var editor: host.editor
    // Read from the list (as requestAt), so that a request just written shows once it is known.
    readonly property var request: Workspace.ai.requests.find(r => r.path === editor.path && r.start <= editor.cursorPosition
                                                                   && editor.cursorPosition <= r.end) ?? ({})
    readonly property bool known: request.id !== undefined
    readonly property bool conversation: request.kind === "conversation"
    readonly property string status: request.status || ""
    readonly property var parts: known ? request.parts : []
    // Its first question, not sent yet: written in the box.
    readonly property bool writing: status === "new" && parts.length === 1
    // A later question written in the source and not sent yet: Send sends it.
    readonly property bool waiting: status === "new" && parts.length > 1
    readonly property bool working: status === "working"
    spacing: 8

    // The request's own text into the box when another request is shown; an empty one (just
    // inserted) is to be written at once. (Read from the request itself: the properties made
    // from it may not follow it yet.)
    function shown() {
        if (request.id === undefined || box.editing)
            return
        const first = request.status === "new" && request.parts.length === 1
        box.text = first ? request.parts[0] : ""
        if (first && box.text === "")
            Qt.callLater(box.edit) // once it shows
    }
    onRequestChanged: shown()
    Component.onCompleted: shown()

    // What the box holds, sent: the first question written, or the next one added; a question
    // written in the source and not sent yet goes as it is.
    function send() {
        let id = request.id
        if (writing) {
            id = Workspace.ai.setPrompt(id, box.text)
            if (id === "" || box.text.trim() === "")
                return
            Workspace.ai.send(id)
        } else if (box.text.trim() !== "") {
            Workspace.ai.refine(id, box.text)
        } else if (status === "new") {
            Workspace.ai.send(id)
        } else {
            return
        }
        box.text = ""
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
        Icon { name: "sparkles"; size: 15; color: Theme.syntaxFunction }
        UiText {
            text: card.conversation ? "AI conversation" : "AI question"
            font.weight: Font.Medium
        }
        UiText {
            objectName: "aiStatus"
            Layout.fillWidth: true
            text: !card.known || card.writing ? ""
                : card.working ? "· working…"
                : card.status === "answered" ? (card.conversation ? "· answered on the page" : "· answered")
                : "· not sent"
            color: card.status === "answered" ? Theme.successText : Theme.faint
            font.pixelSize: Theme.small
            elide: Text.ElideRight
        }
        PButton {
            objectName: "aiRemove"
            visible: card.known
            variant: "ghost"
            iconName: "trash"
            implicitWidth: implicitHeight
            onClicked: { Workspace.ai.remove(card.request.id); card.host.done() }
            Accessible.name: "Remove the request"
        }
    }
    AiCardAnswers {
        objectName: "aiAnswers"
        visible: card.known && !card.writing && !card.conversation
        Layout.fillWidth: true
        parts: card.parts
        language: card.editor.language.id
    }
    // The edits it asked for, waiting for an answer (each an ordinary edit once accepted).
    Repeater {
        model: card.known ? Workspace.ai.edits.filter(e => e.request === card.request.id) : []
        delegate: AiEditCard {
            required property var modelData
            Layout.fillWidth: true
            path: modelData.path
            line: modelData.line
            oldText: modelData.oldText
            newText: modelData.newText
            pending: true
            placeable: false // the card is the request's, where the cursor is
            onAccepted: Workspace.ai.acceptEdit(modelData.id)
            onRejected: Workspace.ai.rejectEdit(modelData.id)
        }
    }
    AiPermissions { Layout.fillWidth: true }
    AiWorking {
        Layout.fillWidth: true
        working: card.working && Workspace.ai.working
        onStopped: Workspace.ai.stop()
    }
    UiText {
        objectName: "aiUnsent"
        visible: card.known && card.waiting
        Layout.fillWidth: true
        text: "“" + (card.parts[card.parts.length - 1] || "").replace(/\s+/g, " ") + "” is not sent yet: Send sends it."
        color: Theme.muted
        font.pixelSize: Theme.small
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        maximumLineCount: 3
    }
    UiText {
        visible: Workspace.ai.lastError !== ""
        Layout.fillWidth: true
        text: Workspace.ai.lastError
        color: Theme.dangerText
        font.pixelSize: Theme.small
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    RowLayout {
        visible: card.known && !card.working
        Layout.fillWidth: true
        spacing: 6
        AiAskBox {
            id: box
            objectName: card.writing ? "aiPrompt" : "aiFollowUp"
            Layout.fillWidth: true
            placeholderText: card.writing ? (card.conversation ? "Your question, answered on the page…" : "Your question…")
                                          : "Ask a follow-up…"
            onSubmitted: card.send()
        }
        PButton {
            objectName: "aiSend"
            Layout.alignment: Qt.AlignBottom
            variant: "primary"
            iconName: "send"
            enabled: box.text.trim() !== "" || card.waiting
            onClicked: card.send()
            Accessible.name: "Send"
        }
    }
}
