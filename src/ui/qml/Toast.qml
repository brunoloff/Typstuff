pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Typstuff

// A word along the bottom of the source that goes by itself: where a jump came from, what a
// command did. It may offer actions ([{text, run}], "Open" after an export): then it stays a
// little longer, and while the mouse is on it.
Rectangle {
    id: toast
    property alias text: label.text
    property var actions: []
    property bool shown: false

    function show(text, actions) {
        toast.text = text
        toast.actions = actions ?? []
        shown = true
        timer.restart()
    }

    visible: opacity > 0
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 150 } }
    width: row.implicitWidth + 24
    height: actions.length > 0 ? 34 : 28
    radius: Theme.radius
    color: Theme.surface
    border.width: 1
    border.color: Theme.borderStrong

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8
        UiText { id: label; color: Theme.muted; font.pixelSize: Theme.small }
        Repeater {
            model: toast.actions
            delegate: PButton {
                required property var modelData
                objectName: "toastAction"
                text: modelData.text
                variant: "ghost"
                implicitHeight: 24
                font.pixelSize: Theme.small
                onClicked: { toast.shown = false; modelData.run() }
            }
        }
    }
    HoverHandler { id: hover }
    Timer {
        id: timer
        interval: toast.actions.length > 0 ? 8000 : 4000
        onTriggered: hover.hovered ? restart() : toast.shown = false
    }
}
