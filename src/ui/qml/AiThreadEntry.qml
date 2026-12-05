pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Typstuff

// One event of the AI conversation (docs/ai.md, "The conversation"): a message typed in the
// panel (on the right, with where it was sent from), the assistant's reply (Markdown, which can
// be selected and copied), an edit it proposed (with Accept and Reject while it waits), or a
// line for what happened to a request written in the text (sent, answered, removed; it goes to
// the request while it is there), to a run (stopped) or to what it asked permission for (allowed,
// denied).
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
    readonly property var request: kind === "question" || kind === "conversation"
                                   ? ai.requests.find(r => r.path === entry.modelData.path && r.parts[0] === entry.modelData.request)
                                   : undefined

    Loader {
        id: loader
        width: entry.width
        sourceComponent: entry.kind === "chat" && entry.event === "sent" ? asked
                         : entry.kind === "chat" && entry.event === "answered" ? replied
                         : entry.kind === "edit" && entry.event === "proposed" ? proposed
                         : happened
    }

    Component {
        id: asked
        Item {
            implicitHeight: bubble.height
            Rectangle {
                id: bubble
                anchors.right: parent.right
                // As wide as its longest line unwrapped, up to most of the panel.
                width: Math.min(parent.width * 0.88, Math.max(messageWidth.advanceWidth, placeWidth.advanceWidth) + 24)
                TextMetrics { id: messageWidth; font: message.font; text: message.text }
                TextMetrics { id: placeWidth; font: place.font; text: place.text }
                height: column.implicitHeight + 14
                radius: Theme.cardRadius
                color: Theme.accentBg
                ColumnLayout {
                    id: column
                    anchors.fill: parent
                    anchors.margins: 7
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 2
                    UiText {
                        id: message
                        Layout.fillWidth: true
                        text: entry.modelData.request || ""
                        color: Theme.accentText
                        wrapMode: Text.Wrap
                    }
                    UiText {
                        id: place
                        Layout.fillWidth: true
                        text: (entry.modelData.path || "") + (entry.modelData.line ? ", line " + entry.modelData.line : "")
                              + (entry.modelData.selection ? " · the selection" : "")
                        color: Theme.accentText
                        opacity: 0.7
                        font.pixelSize: Theme.caption
                    }
                }
            }
        }
    }
    Component {
        id: replied
        RowLayout {
            spacing: 8
            Icon { name: "sparkles"; size: 14; color: Theme.syntaxFunction; Layout.alignment: Qt.AlignTop; Layout.topMargin: 2 }
            TextEdit {
                objectName: "aiReply"
                Layout.fillWidth: true
                text: entry.modelData.text || ""
                textFormat: TextEdit.MarkdownText
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                font.family: Theme.sansFont
                font.pixelSize: Theme.body
                color: Theme.ink
                selectionColor: Theme.accentBg
                selectedTextColor: Theme.ink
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
            opacity: pending ? 1 : 0.6 // decided: the line after it says how
            onPlaceChosen: entry.placeChosen(entry.modelData.path, entry.pendingEdit ? entry.pendingEdit.position : 0)
            onAccepted: entry.ai.acceptEdit(entry.modelData.id)
            onRejected: entry.ai.rejectEdit(entry.modelData.id)
        }
    }
    Component {
        id: happened
        RowLayout {
            spacing: 6
            Icon {
                name: entry.kind === "question" ? "sparkles" : entry.kind === "conversation" ? "users"
                      : entry.event === "accepted" || entry.event === "allowed" ? "check"
                      : entry.event === "stopped" || entry.event === "denied" ? "x" : "arrowsDiff"
                size: 12
                color: Theme.faint
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: 2
            }
            UiText {
                readonly property string what: ({ "sent": "Sent", "proposed": "Proposed", "answered": "Answered",
                                                  "accepted": "Accepted", "rejected": "Rejected", "removed": "Removed",
                                                  "stopped": "Stopped", "allowed": "Allowed", "denied": "Denied" })[entry.event] || entry.event
                Layout.fillWidth: true
                text: (entry.kind === "edit" ? what + " the edit in " + entry.modelData.path
                       : entry.kind === "run" ? what
                       : entry.kind === "permission" ? what + ": " + (entry.modelData.text || "")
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
}
