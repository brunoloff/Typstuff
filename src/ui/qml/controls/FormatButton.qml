import QtQuick
import QtQuick.Controls
import QtQuick.Templates as T
import PeerType

// A toolbar button: an icon in a rounded square, tinted while its style is on (bold where the
// cursor is, say), faded where it does not apply. A click never takes the keyboard from the
// text; Tab can bring it here (from the rail, say), and then a ring shows it.
T.AbstractButton {
    id: control
    property string iconName
    property bool on: false
    property string tip: ""

    implicitWidth: 28
    implicitHeight: 28
    focusPolicy: Qt.TabFocus
    hoverEnabled: true
    opacity: enabled ? 1 : 0.32
    Accessible.name: tip

    background: Rectangle {
        radius: 6
        color: control.on ? Theme.accentBg
             : control.down ? Theme.neutral
             : control.hovered ? Theme.hover : "transparent"
        border.width: control.visualFocus ? 2 : 0
        border.color: Theme.accent
        Behavior on color { ColorAnimation { duration: 90 } }
    }
    contentItem: Item {
        Icon {
            anchors.centerIn: parent
            name: control.iconName
            size: 16
            color: control.on ? Theme.accentText : Theme.ink
        }
    }

    // Once used, its tip has said what it needed to: it goes until the mouse comes back. A hover
    // given back by a menu closing over it is no coming back (Tips).
    property bool used: false
    onPressed: used = true
    onHoveredChanged: used = hovered && Tips.fromClosing()
    ToolTip.visible: hovered && !used && tip !== ""
    ToolTip.delay: 600
    ToolTip.text: tip
}
