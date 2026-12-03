import QtQuick
import QtQuick.Layouts
import Typstuff

// An AI request at the cursor on the pages (docs/ai.md): what it asks and where it is, and what
// to do with it: Send it; a fill-in's proposal Accepted (it replaces the request) or Rejected (it
// goes, the request stays); Remove the whole request; a field to refine the proposal or follow
// up a question (Enter sends it).
ColumnLayout {
    id: card
    required property var host
    readonly property var editor: host.editor
    readonly property var request: Workspace.ai.requestAt(editor.path, editor.cursorPosition)
    readonly property bool known: request.id !== undefined
    readonly property bool fill: request.kind === "fill"
    readonly property string status: request.status || ""
    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Icon { name: "sparkles"; size: 15; color: "#534AB7" }
        UiText {
            Layout.fillWidth: true
            text: !card.known ? "AI request"
                : card.status === "working" ? (Workspace.ai.working ? "The assistant is working on it…" : "Sent")
                : card.status === "proposed" ? "A proposal for “" + card.request.parts[0] + "”"
                : card.status === "answered" ? "Answered"
                : card.fill ? "Not sent yet" : "A question, not sent yet"
            color: Theme.muted
            font.pixelSize: Theme.small
            elide: Text.ElideRight
        }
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
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        PButton {
            objectName: "aiSend"
            visible: card.known && card.status === "new"
            variant: "primary"
            iconName: "send"
            text: "Send"
            onClicked: Workspace.ai.send(card.request.id)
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
    PTextField {
        id: field
        objectName: "aiRefine"
        visible: card.status === "proposed" || card.status === "answered"
        Layout.fillWidth: true
        implicitHeight: 28
        placeholderText: card.fill ? "Change it: warmer, shorter, in Portuguese…" : "Ask a follow-up…"
        Keys.onReturnPressed: send()
        Keys.onEnterPressed: send()
        function send() {
            if (text.trim() === "")
                return
            Workspace.ai.refine(card.request.id, text)
            text = ""
        }
    }
}
