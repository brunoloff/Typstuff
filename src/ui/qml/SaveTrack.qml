import QtQuick
import PeerType

// The steps edits go through, as a track of icons: those reached drawn firmly, the current one
// in its tone and with its own icon, those to come faint. Hovering a step tells what it means.
Item {
    id: track
    property var steps: []      // [{key, icon, label, detail}] (SaveState.steps)
    property int at: 0          // the step reached
    property string tone: ""    // the current step's tone
    property string icon: ""    // the current step's icon, when it differs (a failure)
    // The detail of the step under the pointer, or "" when none is.
    readonly property string hoveredDetail: {
        for (let i = 0; i < steps.length; ++i) {
            const step = repeater.itemAt(i)
            if (step && step.hovered)
                return steps[i].detail
        }
        return ""
    }
    readonly property real stepWidth: steps.length > 0 ? width / steps.length : 0
    implicitHeight: 52

    Repeater {
        id: repeater
        model: track.steps
        delegate: Item {
            id: step
            required property var modelData
            required property int index
            readonly property bool reached: index <= track.at
            readonly property bool current: index === track.at
            readonly property bool hovered: hover.hovered
            readonly property color ink: current ? Theme.toneText(track.tone) : reached ? Theme.muted : Theme.faint
            x: index * track.stepWidth
            width: track.stepWidth
            height: track.height
            Accessible.role: Accessible.StaticText
            Accessible.name: modelData.label + ": " + modelData.detail

            Rectangle { // the line from the step before
                visible: step.index > 0
                x: -track.stepWidth / 2 + 16
                y: 14
                width: track.stepWidth - 32
                height: 2
                radius: 1
                color: step.reached ? Theme.muted : Theme.borderStrong
            }
            Rectangle {
                id: dot
                anchors.horizontalCenter: parent.horizontalCenter
                width: 30
                height: 30
                radius: 15
                color: hover.hovered ? Theme.neutral : Theme.surface
                border.width: step.current ? 2 : 1.5
                border.color: step.current || step.reached ? step.ink : Theme.borderStrong
                Icon {
                    anchors.centerIn: parent
                    name: step.current && track.icon !== "" ? track.icon : step.modelData.icon
                    size: 16
                    color: step.ink
                }
            }
            UiText {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: dot.bottom
                anchors.topMargin: 4
                text: step.modelData.label
                font.pixelSize: Theme.small - 1
                font.weight: step.current ? Font.Medium : Font.Normal
                color: step.current ? Theme.ink : step.reached ? Theme.muted : Theme.faint
            }
            HoverHandler { id: hover }
        }
    }
}
