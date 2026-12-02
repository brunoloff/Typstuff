pragma ComponentBehavior: Bound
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
    // Left and Right in the open menu: the menu beside it (Right on an item with a submenu
    // opens that instead). The keys go to the menu beside, not back to the text.
    signal neighbourWanted(Item from, int direction)
    property bool walking: false
    function walkTo(other) {
        walking = true
        menu.close()
        other.clicked()
    }
    // The shortcuts are the menu's children: a shortcut outside an open menu is blocked by it.
    Component {
        id: walk
        Shortcut {
            required property int direction
            sequence: direction < 0 ? "Left" : "Right"
            enabled: button.menu.visible && (direction < 0 || !button.opensSubmenu())
            onActivated: button.neighbourWanted(button, direction)
        }
    }
    function opensSubmenu() {
        const item = menu.currentIndex >= 0 ? menu.itemAt(menu.currentIndex) : null
        return item !== null && item.subMenu !== null // qmllint disable missing-property
    }
    Component.onCompleted: {
        for (const direction of [-1, 1])
            walk.createObject(menu, { direction: direction })
    }
    function afterMenu() {
        if (walking) {
            walking = false
            return
        }
        const f = button.Window.activeFocusItem
        // A menu reached with Left or Right leaves the keyboard with the button first clicked.
        const onAButton = f && f.objectName.startsWith("menu:")
        if (!f || onAButton || f === button.Window.contentItem || f === menu || f === menu.contentItem)
            keysLeft()
    }
    Connections {
        target: button.menu
        function onClosed() { Qt.callLater(button.afterMenu) }
    }
}
