import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import PeerType

// Hangs from the AI button (docs/ai.md): the assistant's tool and what it is doing, the open
// requests in the project (each to go to or send; Send all), the project's AI history and
// whether it is local or shared, and the tool's settings.
T.Popup {
    id: popover
    signal goTo(string path, int position)
    width: 420
    padding: 14
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
    parent: T.Overlay.overlay
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside
    background: Card { border.color: Theme.borderStrong }

    function openAt(item) {
        const point = item.mapToItem(T.Overlay.overlay, item.width, item.height)
        x = Math.max(8, point.x - width)
        y = point.y + 6
        open()
    }
    readonly property var ai: Workspace.ai
    readonly property bool custom: Workspace.settings.aiTool === "custom"
    readonly property int unsent: ai.requests.filter(r => r.status === "new").length

    contentItem: ColumnLayout {
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            Icon { name: "sparkles"; size: 17; color: "#534AB7" }
            UiText { text: "Assistant"; font.weight: Font.Medium; Layout.fillWidth: true }
            Rectangle { width: 7; height: 7; radius: 4; color: popover.ai.working ? Theme.warningBorder : Theme.successText }
            UiText {
                text: (popover.custom ? "Custom command" : "Claude Code") + " · " + (popover.ai.working ? "working…" : "idle")
                color: Theme.muted
                font.pixelSize: Theme.small
            }
        }
        UiText {
            visible: popover.ai.lastError !== ""
            Layout.fillWidth: true
            text: popover.ai.lastError
            color: Theme.dangerText
            font.pixelSize: Theme.small
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }

        // The requests written in the project.
        RowLayout {
            Layout.fillWidth: true
            UiText { text: "Requests"; color: Theme.muted; font.pixelSize: Theme.small; Layout.fillWidth: true }
            PButton {
                visible: popover.unsent > 0
                iconName: "send"
                text: "Send all (" + popover.unsent + ")"
                onClicked: popover.ai.sendAll()
            }
        }
        UiText {
            visible: popover.ai.requests.length === 0
            Layout.fillWidth: true
            text: "None. Write #ai[what to write here] or #ai-question[a question] in the text."
            color: Theme.faint
            font.pixelSize: Theme.small
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        Repeater {
            model: popover.ai.requests.slice(0, 8)
            delegate: RowLayout {
                id: row
                required property var modelData
                Layout.fillWidth: true
                spacing: 8
                Icon { name: row.modelData.kind === "fill" ? "pencil" : "help"; size: 14; color: Theme.muted }
                UiText {
                    Layout.fillWidth: true
                    text: row.modelData.parts[0].replace(/\s+/g, " ").slice(0, 200)
                    wrapMode: Text.NoWrap
                    maximumLineCount: 1
                    elide: Text.ElideRight
                    font.pixelSize: Theme.small
                    TapHandler { onTapped: { popover.goTo(row.modelData.path, row.modelData.start); popover.close() } }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
                UiText {
                    text: row.modelData.path.slice(row.modelData.path.lastIndexOf("/") + 1) + ":" + row.modelData.line
                    color: Theme.faint
                    font.pixelSize: Theme.small
                }
                UiText {
                    text: ({ "new": "not sent", "working": "working…", "proposed": "proposal ready", "answered": "answered" })[row.modelData.status] || ""
                    color: row.modelData.status === "proposed" || row.modelData.status === "answered" ? Theme.successText : Theme.faint
                    font.pixelSize: Theme.small
                }
            }
        }
        Hairline { Layout.fillWidth: true }

        // The tool.
        RowLayout {
            Layout.fillWidth: true
            UiText { text: "Tool"; color: Theme.muted; font.pixelSize: Theme.small; Layout.preferredWidth: 56 }
            Segmented {
                options: ["Claude Code", "Custom command"]
                current: popover.custom ? 1 : 0
                onChosen: index => Workspace.settings.aiTool = index === 1 ? "custom" : "claude"
            }
        }
        PTextField {
            visible: popover.custom
            Layout.fillWidth: true
            implicitHeight: 28
            font.pixelSize: Theme.small
            text: Workspace.settings.aiCommand
            placeholderText: "codex exec {prompt}   ({prompt} and {mcp_config} are filled in)"
            onEditingFinished: Workspace.settings.aiCommand = text
        }

        // The history.
        RowLayout {
            Layout.fillWidth: true
            UiText { text: "History"; color: Theme.muted; font.pixelSize: Theme.small; Layout.preferredWidth: 56 }
            Segmented {
                objectName: "aiHistoryChoice"
                options: ["Local only", "Shared"]
                current: popover.ai.historyShared ? 1 : 0
                onChosen: index => popover.ai.historyShared = index === 1
            }
        }
        UiText {
            Layout.fillWidth: true
            text: popover.ai.historyShared ? "Kept in .peertype/ai/ and committed with the project."
                                           : "Kept in .peertype/ai/ on this computer, out of the project's commits."
            color: Theme.faint
            font.pixelSize: Theme.small
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        Repeater {
            model: popover.ai.history.slice(0, 4)
            // One line each: a proposal can run to many (it is shown whole in the document).
            delegate: UiText {
                required property var modelData
                Layout.fillWidth: true
                text: (modelData.event + " · " + (modelData.request || "") + (modelData.text ? " → " + modelData.text : ""))
                      .replace(/\s+/g, " ").slice(0, 200)
                color: Theme.muted
                font.pixelSize: Theme.small
                wrapMode: Text.NoWrap
                maximumLineCount: 1
                elide: Text.ElideRight
                clip: true
            }
        }
    }
}
