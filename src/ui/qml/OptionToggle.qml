import QtQuick
import QtQuick.Controls
import QtQuick.Templates as T
import PeerType

// A search option that is on or off (match case "Aa", whole word "ab"): a few letters in a
// rounded square, tinted while on. It never takes the keyboard from the field.
T.AbstractButton {
    id: control
    property string tip: ""
    property bool underlined: false

    checkable: true
    implicitWidth: 26
    implicitHeight: 24
    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    Accessible.name: tip
    Accessible.checkable: true
    Accessible.checked: checked

    background: Rectangle {
        radius: 5
        color: control.checked ? Theme.accentBg : control.hovered ? Theme.hover : "transparent"
        border.width: control.checked ? 1 : 0
        border.color: Theme.accent
    }
    contentItem: UiText {
        text: control.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.family: Theme.monoFont
        font.pixelSize: Theme.small
        font.underline: control.underlined
        color: control.checked ? Theme.accentText : Theme.muted
    }
    ToolTip.visible: hovered && tip !== ""
    ToolTip.delay: 600
    ToolTip.text: tip
}
