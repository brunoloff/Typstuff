import QtQuick
import PeerType
import "SaveState.js" as SaveState

// How safe the edits are, as one icon that changes: grey while the edits are on their way,
// green once they are as safe as this project allows, blue for news, amber when it needs you,
// red when it failed. Hovering or clicking it opens the save popover with the steps.
Item {
    id: saveIcon
    property string status: Workspace.scribe.status
    property bool unsaved: Workspace.unsaved
    property string remoteNote: Workspace.scribe.remoteNote
    property bool hasRemote: Workspace.scribe.hasRemote
    property string error: Workspace.scribe.state
    property string notice: Workspace.scribe.notice
    readonly property bool hovered: area.hovered
    signal clicked()

    readonly property var saveState: ({ status: status, unsaved: unsaved, remoteNote: remoteNote,
                                        hasRemote: hasRemote, branch: Workspace.branch,
                                        autosavedAt: Workspace.scribe.autosavedAt,
                                        statusText: Workspace.scribe.statusText,
                                        error: error, notice: notice })
    readonly property var look: SaveState.describe(saveState)
    implicitWidth: 30
    implicitHeight: 28
    Accessible.role: Accessible.Button
    Accessible.name: look.title

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: area.hovered ? Theme.neutral : "transparent"
    }
    Icon {
        anchors.centerIn: parent
        name: saveIcon.look.icon
        size: 18
        color: Theme.toneText(saveIcon.look.tone)
    }
    HoverHandler { id: area; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: saveIcon.clicked() }
}
