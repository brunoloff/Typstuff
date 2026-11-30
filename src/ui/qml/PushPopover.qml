import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import PeerType
import "SaveState.js" as SaveState

// Hangs from the save icon: how safe the edits are, as a track of steps that explain themselves
// on hover; then the commits the scribe is about to make, one per author, with messages to edit,
// and what the remote has that will be merged first. Hovering the icon opens it until the
// pointer leaves both; clicking (or using it) keeps it open.
T.Popup {
    id: popover
    property var stages: []
    property var messages: ({})
    property bool pinned: false
    property bool anchorHovered: false
    property Item anchor: null
    readonly property var saveState: ({ status: Workspace.scribe.status, unsaved: Workspace.unsaved,
                                        remoteNote: Workspace.scribe.remoteNote,
                                        hasRemote: Workspace.scribe.hasRemote, branch: Workspace.branch,
                                        autosavedAt: Workspace.scribe.autosavedAt,
                                        statusText: Workspace.scribe.statusText,
                                        error: Workspace.scribe.state, notice: Workspace.scribe.notice })
    readonly property var look: SaveState.describe(saveState)
    readonly property bool repository: Workspace.scribe.status !== "local"
    width: 420
    padding: 16
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
    parent: T.Overlay.overlay
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside
    background: Card { border.color: Theme.borderStrong }

    function refresh() {
        stages = Workspace.scribe.pushPreview()
        const given = {}
        for (const stage of stages)
            given[stage.key] = stage.message
        messages = given
        Workspace.scribe.checkRemote()
    }
    function openAt(item, pin) {
        pinned = pin !== false
        if (opened)
            return
        anchor = item
        const point = item.mapToItem(T.Overlay.overlay, item.width, item.height)
        x = Math.max(8, point.x - width)
        y = point.y + 6
        refresh()
        open()
    }
    // The icon is hovered (on) or left: opens after a moment; closes once neither is hovered.
    function hoverAnchor(item, on) {
        anchorHovered = on
        anchor = item
        if (on && !opened)
            hoverOpen.restart()
        else
            hoverOpen.stop()
        hoverClose.restart()
    }
    onClosed: pinned = false
    readonly property Timer hoverOpen: Timer {
        interval: 300
        onTriggered: if (popover.anchorHovered) popover.openAt(popover.anchor, false)
    }
    readonly property Timer hoverClose: Timer {
        interval: 400
        onTriggered: if (popover.opened && !popover.pinned && !popover.anchorHovered && !inside.hovered) popover.close()
    }
    function openDetached() {
        pinned = true
        x = parent.width - width - 12
        y = 50
        refresh()
        open()
    }

    contentItem: ColumnLayout {
        spacing: 10
        HoverHandler {
            id: inside
            onHoveredChanged: popover.hoverClose.restart()
        }
        TapHandler { onPressedChanged: if (pressed) popover.pinned = true }
        RowLayout {
            spacing: 8
            Icon { name: popover.look.icon; size: 18; color: Theme.toneText(popover.look.tone) }
            UiText { Layout.fillWidth: true; text: popover.look.title; font.weight: Font.Medium }
        }
        SaveTrack {
            id: saveTrack
            Layout.fillWidth: true
            steps: SaveState.steps(popover.saveState)
            at: popover.look.at
            tone: popover.look.tone
            icon: popover.look.icon
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: explanation.implicitHeight + 16
            radius: Theme.radius
            color: Theme.neutral
            UiText {
                id: explanation
                anchors.fill: parent
                anchors.margins: 8
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.pixelSize: Theme.small
                color: Theme.muted
                text: saveTrack.hoveredDetail !== "" ? saveTrack.hoveredDetail : popover.look.detail
            }
        }
        UiText {
            visible: popover.stages.length > 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: Theme.small
            color: Theme.muted
            text: (Workspace.scribe.isScribe ? "You are the scribe and will make these commits."
                   : Workspace.scribe.scribeName !== "" ? Workspace.scribe.scribeName + " is the scribe and will make these commits."
                   : "Nobody here can commit.") + " Each is authored by the person who wrote it."
        }
        Repeater {
            model: popover.stages
            delegate: Rectangle {
                id: stage
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: stageColumn.implicitHeight + 16
                radius: Theme.radius
                border.width: 1
                border.color: Theme.border
                color: Theme.surface
                ColumnLayout {
                    id: stageColumn
                    anchors.fill: parent
                    anchors.margins: 8
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 6
                    RowLayout {
                        spacing: 8
                        Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4; color: Theme.personColor(stage.modelData.color) }
                        UiText { text: stage.modelData.name; font.weight: Font.Medium }
                        UiText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            font.pixelSize: Theme.small
                            color: Theme.faint
                            text: stage.modelData.files + " · +" + stage.modelData.added + " −" + stage.modelData.removed
                        }
                    }
                    PTextField {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        font.pixelSize: Theme.small
                        text: stage.modelData.message
                        onTextEdited: popover.messages[stage.modelData.key] = text
                    }
                }
            }
        }
        Row {
            visible: Workspace.scribe.remoteNote !== "" && popover.look.tone !== "accent" // else said above
            spacing: 6
            Layout.fillWidth: true
            Icon { name: "gitMerge"; size: 14; color: Theme.muted }
            UiText { text: Workspace.scribe.remoteNote; font.pixelSize: Theme.small; color: Theme.muted; width: popover.width - 52; wrapMode: Text.Wrap; elide: Text.ElideNone }
        }
        Row {
            visible: Workspace.scribe.conflictCount > 0
            spacing: 6
            Icon { name: "alertTriangle"; size: 14; color: Theme.warningText }
            UiText { text: "Resolve the conflicts first; committing waits for them."; font.pixelSize: Theme.small; color: Theme.warningText }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            spacing: 8
            PButton {
                visible: popover.repository && popover.stages.length > 0
                text: "Save to folder only"
                onClicked: { Workspace.save(); popover.close() }
            }
            Item { Layout.fillWidth: true }
            PButton {
                visible: popover.stages.length > 0 && Workspace.branch !== ""
                variant: "primary"
                iconName: Workspace.scribe.hasRemote ? "cloudUpload" : "gitCommit"
                text: Workspace.scribe.hasRemote ? "Commit and push" : "Commit"
                enabled: Workspace.scribe.conflictCount === 0 && Workspace.scribe.scribeName !== ""
                onClicked: { Workspace.saveAndPushWith(popover.messages); popover.close() }
            }
        }
    }
}
