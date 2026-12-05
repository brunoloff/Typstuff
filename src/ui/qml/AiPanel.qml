pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Typstuff

// The AI tab (docs/ai.md, "The conversation"): the requests written in the text, each to go
// to; the project's conversation with the assistant, oldest first, with the edits it proposed
// to accept or reject (all at once when there are several); and a box to ask, which sends the
// file, the cursor and the selection with what is written.
Item {
    id: panel
    required property var editor // EditorPane: the cursor and the selection sent with a message
    property string currentFile
    signal placeChosen(string path, int position)
    readonly property var ai: Workspace.ai
    readonly property bool hasSelection: editor.hasSelection
    readonly property alias threadView: thread // for the app's tests
    readonly property alias askField: box

    function send() {
        if (box.text.trim() === "")
            return
        ai.ask(box.text, currentFile, editor.cursorPosition, hasSelection ? editor.selectedText : "")
        box.text = ""
    }
    // The box, with a draft to finish ("Translate the selection into "), and the keyboard.
    function compose(draft) {
        box.text = draft
        box.edit()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Icon { name: "sparkles"; size: 15; color: Theme.syntaxFunction }
            UiText { text: "Assistant"; font.weight: Font.Medium; Layout.fillWidth: true }
            UiText {
                objectName: "aiToolName"
                readonly property string model: Workspace.settings.aiModel
                text: Workspace.settings.aiTool === "custom" ? "Custom command"
                    : "Claude Code" + (model === "" ? "" : " · " + model.charAt(0).toUpperCase() + model.slice(1))
                color: Theme.faint
                font.pixelSize: Theme.small
            }
        }
        UiText {
            visible: panel.ai.lastError !== ""
            Layout.fillWidth: true
            text: panel.ai.lastError
            color: Theme.dangerText
            font.pixelSize: Theme.small
            wrapMode: Text.Wrap
        }

        SectionTitle { text: "In the text"; visible: panel.ai.requests.length > 0 }
        Repeater {
            model: panel.ai.requests.slice(0, 6)
            delegate: AiRequestRow {
                Layout.fillWidth: true
                onChosen: (path, position) => panel.placeChosen(path, position)
            }
        }
        Hairline { Layout.fillWidth: true; visible: panel.ai.requests.length > 0 }

        ListView {
            id: thread
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 12
            boundsBehavior: Flickable.StopAtBounds
            model: panel.ai.thread
            delegate: AiThreadEntry {
                width: ListView.view.width
                ai: panel.ai
                onPlaceChosen: (path, position) => panel.placeChosen(path, position)
            }
            // The latest in view: on news, and as the list's room changes, unless scrolled back.
            property bool following: true
            onMovementEnded: following = atYEnd
            onCountChanged: { following = true; Qt.callLater(positionViewAtEnd) }
            onHeightChanged: if (following) Qt.callLater(positionViewAtEnd)
            UiText {
                visible: thread.count === 0 && !panel.ai.working
                width: thread.width
                text: "Ask about the document, or for a change: the assistant answers here, and proposes edits for you to accept or reject."
                color: Theme.faint
                font.pixelSize: Theme.small
                wrapMode: Text.Wrap
            }
        }

        AiPermissions { Layout.fillWidth: true }
        AiWorking {
            Layout.fillWidth: true
            working: panel.ai.working
            onStopped: panel.ai.stop()
        }

        // Several edits waiting (a review): all at once.
        RowLayout {
            visible: panel.ai.edits.length > 1
            Layout.fillWidth: true
            spacing: 6
            UiText { text: panel.ai.edits.length + " edits waiting"; color: Theme.muted; font.pixelSize: Theme.small; Layout.fillWidth: true }
            PButton { objectName: "aiAcceptAll"; text: "Accept all"; onClicked: panel.ai.acceptAllEdits() }
            PButton { objectName: "aiRejectAll"; variant: "ghost"; text: "Reject all"; onClicked: panel.ai.rejectAllEdits() }
        }

        // What goes with a message: where the cursor is, and the selection.
        RowLayout {
            Layout.fillWidth: true
            visible: panel.currentFile !== ""
            spacing: 4
            Icon { name: panel.hasSelection ? "highlight" : "currentLocation"; size: 12; color: Theme.faint }
            UiText {
                Layout.fillWidth: true
                text: panel.currentFile + ", line " + Workspace.lineOf(panel.currentFile, panel.editor.cursorPosition)
                      + (panel.hasSelection ? " · the selection (" + panel.editor.selectedText.length + " characters)" : "")
                color: Theme.faint
                font.pixelSize: Theme.caption
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            AiAskBox {
                id: box
                Layout.fillWidth: true
                placeholderText: panel.hasSelection ? "Ask about the selection, or how to change it…" : "Ask, or ask for an edit…"
                onSubmitted: panel.send()
            }
            PButton {
                objectName: "aiSend"
                Layout.alignment: Qt.AlignBottom
                variant: "primary"
                iconName: "send"
                enabled: box.text.trim() !== ""
                onClicked: panel.send()
            }
        }
    }
}
