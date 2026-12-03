import QtQuick
import QtQuick.Controls
import Typstuff

// The Record button for bug reports (docs/bug-reports.md), shown while Settings → Editor →
// Bug reports is on: a click starts recording what happens (a red dot and the time show), the
// next one stops it and asks what went wrong.
Rectangle {
    id: button
    objectName: "recordButton"
    readonly property var bugs: Workspace.bugs
    visible: Workspace.settings.bugReports
    enabled: !bugs.pending && !bugs.saving
    implicitHeight: Theme.controlHeight
    implicitWidth: row.implicitWidth + 16
    radius: Theme.radius
    color: hover.hovered ? Theme.hover : "transparent"
    border.width: bugs.recording ? 1 : 0
    border.color: Theme.dangerBorder
    opacity: enabled ? 1 : 0.5

    function toggle() {
        if (bugs.recording)
            bugs.stop()
        else
            bugs.start()
    }
    function clock(seconds) {
        return Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0")
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Rectangle {
            id: dot
            anchors.verticalCenter: parent.verticalCenter
            width: 10
            height: 10
            radius: 5
            color: button.bugs.recording ? Theme.dangerText : "transparent"
            border.width: 2
            border.color: Theme.dangerText
            SequentialAnimation on opacity {
                running: button.bugs.recording
                loops: Animation.Infinite
                onStopped: dot.opacity = 1
                NumberAnimation { to: 0.35; duration: 600 }
                NumberAnimation { to: 1; duration: 600 }
            }
        }
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: Theme.small
            color: button.bugs.recording ? Theme.dangerText : Theme.muted
            text: button.bugs.recording ? button.clock(button.bugs.seconds) + "  Stop" : "Record"
        }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: button.toggle() }
    Accessible.role: Accessible.Button
    Accessible.name: bugs.recording ? "Stop recording the bug" : "Record a bug"
    ToolTip.visible: hover.hovered
    ToolTip.delay: 500
    ToolTip.text: (bugs.recording ? "Stop recording and describe the bug" : "Record a bug: do what goes wrong, then stop")
                  + " (Ctrl+Shift+B)"
}
