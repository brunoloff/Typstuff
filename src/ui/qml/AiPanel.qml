pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import PeerType

// The AI tab (docs/ai.md, "The conversation"): the requests written in the text, each to go
// to; the project's conversation with the assistant, oldest first, with the edits it proposed
// to accept or reject; and a box to ask, which sends the file, the cursor and the selection.
Item {
    id: panel
    required property var editor // EditorPane: the cursor and the selection sent with a message
    property string currentFile
    signal placeChosen(string path, int position)
    readonly property var ai: Workspace.ai
    readonly property alias threadView: thread // for the app's tests
    readonly property alias askField: field

    function send() {
        if (field.text.trim() === "")
            return
        ai.ask(field.text, currentFile, editor.cursorPosition, editor.hasSelection ? editor.selectedText : "")
        field.text = ""
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Icon { name: "sparkles"; size: 15; color: Theme.syntaxFunction }
            UiText { text: "Assistant"; font.weight: Font.Medium; Layout.fillWidth: true }
            Rectangle { width: 7; height: 7; radius: 4; color: panel.ai.working ? Theme.warningBorder : Theme.successText }
            UiText { text: panel.ai.working ? "working…" : "idle"; color: Theme.muted; font.pixelSize: Theme.small }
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
            delegate: RowLayout {
                id: row
                required property var modelData
                Layout.fillWidth: true
                spacing: 6
                Icon { name: row.modelData.kind === "fill" ? "pencil" : "help"; size: 14; color: Theme.muted }
                UiText {
                    Layout.fillWidth: true
                    text: row.modelData.parts[0].replace(/\s+/g, " ")
                    font.pixelSize: Theme.small
                    TapHandler { onTapped: panel.placeChosen(row.modelData.path, row.modelData.start) }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
                UiText {
                    text: ({ "new": "not sent", "working": "working…", "proposed": "proposal ready", "answered": "answered" })[row.modelData.status] || ""
                    color: row.modelData.status === "proposed" || row.modelData.status === "answered" ? Theme.successText : Theme.faint
                    font.pixelSize: Theme.small
                }
            }
        }
        Hairline { Layout.fillWidth: true; visible: panel.ai.requests.length > 0 }

        ListView {
            id: thread
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 10
            boundsBehavior: Flickable.StopAtBounds
            model: panel.ai.thread
            delegate: AiThreadEntry {
                width: ListView.view.width
                ai: panel.ai
                onPlaceChosen: (path, position) => panel.placeChosen(path, position)
            }
            onCountChanged: Qt.callLater(positionViewAtEnd) // the latest in view
            UiText {
                visible: thread.count === 0
                width: thread.width
                text: "Ask about the document, or for a change: the assistant answers here, and proposes edits for you to accept or reject."
                color: Theme.faint
                font.pixelSize: Theme.small
                wrapMode: Text.Wrap
            }
        }

        UiText {
            Layout.fillWidth: true
            visible: panel.currentFile !== ""
            text: "With " + panel.currentFile + ", line " + Workspace.lineOf(panel.currentFile, panel.editor.cursorPosition)
                  + (panel.editor.hasSelection ? " and the selection" : "")
            color: Theme.faint
            font.pixelSize: Theme.caption
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            PTextField {
                id: field
                objectName: "aiAsk"
                Layout.fillWidth: true
                implicitHeight: 30
                placeholderText: "Ask, or ask for an edit…"
                Keys.onReturnPressed: panel.send()
                Keys.onEnterPressed: panel.send()
            }
            PButton { objectName: "aiSend"; iconName: "send"; enabled: field.text.trim() !== ""; onClicked: panel.send() }
        }
    }
}
