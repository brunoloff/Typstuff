import QtQuick
import QtQuick.Layouts
import Typstuff

// Under the AI conversation while the assistant works: three dots that breathe, and Stop.
Item {
    id: row
    property bool working: false
    signal stopped()
    implicitHeight: working ? 28 : 0
    visible: working

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        Icon { name: "sparkles"; size: 14; color: Theme.syntaxFunction }
        Row {
            spacing: 3
            Repeater {
                model: 3
                delegate: Rectangle {
                    id: dot
                    required property int index
                    width: 5
                    height: 5
                    radius: 3
                    color: Theme.syntaxFunction
                    SequentialAnimation on opacity {
                        running: row.working
                        loops: Animation.Infinite
                        PauseAnimation { duration: dot.index * 160 }
                        NumberAnimation { from: 0.25; to: 1; duration: 320 }
                        NumberAnimation { from: 1; to: 0.25; duration: 320 }
                        PauseAnimation { duration: (2 - dot.index) * 160 }
                    }
                }
            }
        }
        UiText { text: "Working"; color: Theme.muted; font.pixelSize: Theme.small; Layout.fillWidth: true }
        PButton { objectName: "aiStop"; variant: "ghost"; iconName: "x"; text: "Stop"; onClicked: row.stopped() }
    }
}
