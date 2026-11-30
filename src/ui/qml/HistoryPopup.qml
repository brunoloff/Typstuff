import QtQuick
import QtQuick.Templates as T
import PeerType

// Alt+Left / Alt+Right held: the places of the history, the newest on top, the one Alt+arrows
// step to chosen; letting go of Alt goes there, Esc stays. A quick Alt+Left is one step back.
T.Popup {
    id: popup
    required property PlaceHistory history
    property int chosen: 0     // an index into history.places
    signal picked(int steps)   // how far from where the editor is (negative: back)

    function step(direction) {
        if (!opened) {
            const target = history.index + direction
            if (target < 0 || target >= history.places.length)
                return
            chosen = target
            open()
            return
        }
        chosen = Math.max(0, Math.min(history.places.length - 1, chosen + direction))
    }
    function pick() {
        const steps = chosen - history.index
        close()
        if (steps !== 0)
            picked(steps)
    }

    parent: T.Overlay.overlay
    x: Math.round((parent.width - width) / 2)
    y: Math.round(parent.height / 5)
    width: 380
    height: Math.min(list.contentHeight + 30, 420)
    padding: 6
    focus: true
    closePolicy: T.Popup.CloseOnPressOutside
    background: Rectangle {
        color: Theme.surface
        radius: Theme.menuRadius
        border.width: 1
        border.color: Theme.borderStrong
    }

    contentItem: Column {
        spacing: 2
        ListView {
            id: list
            width: parent.width
            height: Math.min(contentHeight, 384)
            focus: true
            clip: true
            verticalLayoutDirection: ListView.BottomToTop // the newest on top
            model: popup.history.places
            Keys.onReleased: event => {
                if (event.key === Qt.Key_Alt) {
                    event.accepted = true
                    popup.pick()
                }
            }
            Keys.onEscapePressed: popup.close()
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property int slash: modelData.file.lastIndexOf("/")
                width: ListView.view.width
                height: 30
                radius: Theme.rowRadius
                color: index === popup.chosen ? Theme.neutral : "transparent"
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 8
                    spacing: 8
                    Icon {
                        name: row.index < popup.history.index ? "arrowBackUp"
                            : row.index > popup.history.index ? "arrowForwardUp" : "point"
                        size: 15
                        color: Theme.muted
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    UiText {
                        text: row.modelData.file.slice(row.slash + 1)
                        font.weight: row.index === popup.chosen ? Font.Medium : Font.Normal
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    UiText {
                        text: "line " + row.modelData.line
                        visible: row.modelData.line !== undefined
                        color: Theme.faint
                        font.pixelSize: Theme.small
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                TapHandler {
                    onTapped: {
                        popup.chosen = row.index
                        popup.pick()
                    }
                }
            }
        }
        UiText {
            x: 8
            text: "← → step · let go of Alt to go there"
            color: Theme.faint
            font.pixelSize: Theme.small
        }
    }
}
