import QtQuick
import QtQuick.Templates as T
import PeerType

// A word in the top bar that opens a menu under it.
T.AbstractButton {
    id: button
    property T.Menu menu
    objectName: "menu:" + text
    implicitWidth: label.implicitWidth + 14
    implicitHeight: 26
    hoverEnabled: true
    background: Rectangle {
        radius: Theme.rowRadius
        color: button.menu && button.menu.visible ? Theme.neutral : button.hovered ? Theme.hover : "transparent"
    }
    contentItem: UiText {
        id: label
        text: button.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: button.menu && button.menu.visible ? Theme.ink : Theme.muted
    }
    onClicked: menu.popup(button, 0, button.height + 4)
    // The menu closed and nothing took the keyboard (a dialog or a panel's field would have):
    // it goes back to the text, as after the command palette.
    signal keysLeft()
    function afterMenu() {
        const f = button.Window.activeFocusItem
        if (!f || f === button || f === button.Window.contentItem || f === menu || f === menu.contentItem)
            keysLeft()
    }
    Connections {
        target: button.menu
        function onClosed() { Qt.callLater(button.afterMenu) }
    }
}
