import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Typstuff

// Hangs from the AI button (docs/ai.md): the assistant's tool and what it is doing, the open
// requests in the project (each to go to or send; Send all), the project's AI history and
// whether it is local or shared, the tool's settings, and the way to the AI panel's
// conversation.
T.Popup {
    id: popover
    signal goTo(string path, int position)
    signal conversationWanted()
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
        AiPermissions { Layout.fillWidth: true }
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
            text: "None yet. Add one from the toolbar's AI buttons, or write #ai[a question] or #ai-conversation[a question] in the text (in LaTeX, \\ai{a question} or \\aiconversation{a question})."
            color: Theme.faint
            font.pixelSize: Theme.small
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        Repeater {
            model: popover.ai.requests.slice(0, 8)
            delegate: AiRequestRow {
                Layout.fillWidth: true
                onChosen: (path, position) => { popover.goTo(path, position); popover.close() }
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
        // Claude Code's model: one of these, or another set in settings.json (aiModel).
        RowLayout {
            visible: !popover.custom
            Layout.fillWidth: true
            UiText { text: "Model"; color: Theme.muted; font.pixelSize: Theme.small; Layout.preferredWidth: 56 }
            Segmented {
                objectName: "aiModelChoice"
                readonly property var models: ["sonnet", "opus", "haiku", ""]
                options: ["Sonnet", "Opus", "Haiku", "Default"]
                current: models.indexOf(Workspace.settings.aiModel)
                onChosen: index => Workspace.settings.aiModel = models[index]
            }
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
            text: popover.ai.historyShared ? "Kept in .typstuff/ai/ and committed with the project."
                                           : "Kept in .typstuff/ai/ on this computer, out of the project's commits."
            color: Theme.faint
            font.pixelSize: Theme.small
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        PButton {
            objectName: "aiOpenConversation"
            Layout.fillWidth: true
            iconName: "sparkles"
            text: "Open the conversation"
            onClicked: { popover.conversationWanted(); popover.close() }
        }
    }
}
