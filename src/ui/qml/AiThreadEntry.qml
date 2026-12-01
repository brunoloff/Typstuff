pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import PeerType

// One event of the AI conversation (docs/ai.md, "The conversation"): a message typed in the
// panel, the assistant's reply, an edit it proposed (with Accept and Reject while it waits), or
// a line for what happened to a request written in the text (sent, proposed, answered,
// accepted, rejected, removed), which goes to the request while it is there.
Item {
    id: entry
    required property var modelData
    required property var ai
    signal placeChosen(string path, int position)
    implicitHeight: loader.implicitHeight

    readonly property string event: modelData.event || ""
    readonly property string kind: modelData.kind || ""
    readonly property var pendingEdit: kind === "edit" && event === "proposed"
                                       ? ai.edits.find(e => e.id === entry.modelData.id) : undefined
    // The request this event is about, while it is still in the text.
    readonly property var request: kind === "fill" || kind === "question"
                                   ? ai.requests.find(r => r.path === entry.modelData.path && r.parts[0] === entry.modelData.request)
                                   : undefined

    Loader {
        id: loader
        width: entry.width
        sourceComponent: entry.kind === "chat" && entry.event === "sent" ? asked
                         : entry.kind === "chat" ? replied
                         : entry.kind === "edit" && entry.event === "proposed" ? proposed
                         : happened
    }

    Component {
        id: asked
        Rectangle {
            implicitHeight: askedText.implicitHeight + 12
            radius: Theme.radius
            color: Theme.neutral
            ColumnLayout {
                id: askedText
                anchors.fill: parent
                anchors.margins: 6
                spacing: 2
                UiText {
                    Layout.fillWidth: true
                    text: entry.modelData.request || ""
                    wrapMode: Text.Wrap
                }
                UiText {
                    Layout.fillWidth: true
                    text: (entry.modelData.path || "") + (entry.modelData.line ? ":" + entry.modelData.line : "")
                          + (entry.modelData.selection ? " · on the selection" : "")
                    color: Theme.faint
                    font.pixelSize: Theme.caption
                }
            }
        }
    }
    Component {
        id: replied
        RowLayout {
            spacing: 6
            Icon { name: "sparkles"; size: 14; color: Theme.syntaxFunction; Layout.alignment: Qt.AlignTop }
            UiText {
                objectName: "aiReply"
                Layout.fillWidth: true
                text: entry.modelData.text || ""
                wrapMode: Text.Wrap
            }
        }
    }
    Component {
        id: proposed
        AiEditCard {
            path: entry.modelData.path || ""
            line: entry.pendingEdit ? entry.pendingEdit.line : entry.modelData.line || 0
            oldText: entry.modelData.old || ""
            newText: entry.modelData.text || ""
            pending: entry.pendingEdit !== undefined
            onPlaceChosen: entry.placeChosen(entry.modelData.path, entry.pendingEdit ? entry.pendingEdit.position : 0)
            onAccepted: entry.ai.acceptEdit(entry.modelData.id)
            onRejected: entry.ai.rejectEdit(entry.modelData.id)
        }
    }
    Component {
        id: happened
        UiText {
            readonly property string what: ({ "sent": "Sent", "proposed": "Proposed", "answered": "Answered",
                                              "accepted": "Accepted", "rejected": "Rejected", "removed": "Removed" })[entry.event] || entry.event
            text: (entry.kind === "edit" ? what + " the edit in " + entry.modelData.path
                   : what + " · " + (entry.modelData.request || "") + (entry.modelData.text ? " → " + entry.modelData.text : ""))
                  .replace(/\s+/g, " ")
            color: entry.request ? Theme.muted : Theme.faint
            font.pixelSize: Theme.small
            wrapMode: Text.Wrap
            maximumLineCount: 3
            TapHandler {
                enabled: entry.request !== undefined
                onTapped: entry.placeChosen(entry.request.path, entry.request.start)
            }
            HoverHandler { enabled: entry.request !== undefined; cursorShape: Qt.PointingHandCursor }
        }
    }
}
