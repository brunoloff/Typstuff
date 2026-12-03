import QtQuick
import QtQuick.Templates as T
import PeerType

// A dropdown or context menu: white, hairline border, rounded, rows with icons and shortcuts.
T.Menu {
    id: menu
    property string iconName: "" // as a submenu: its row's icon
    // As wide as the widest row (at least 240), measured again each time it opens: rows change
    // (a label or shortcut that depends on a setting) while it is closed.
    function widest() {
        let widest = 240 - leftPadding - rightPadding
        for (let i = 0; i < count; ++i) // a row may be on its way out (a menu made again)
            widest = Math.max(widest, itemAt(i)?.implicitWidth ?? 0)
        return widest + leftPadding + rightPadding
    }
    implicitWidth: widest()
    // A tip shown when it opens goes: the mouse may still be on its button (the menu opened by
    // the keyboard), whose hover would keep it over the menu bar while the menu is in use.
    onAboutToShow: {
        width = widest()
        rows.closeTip()
    }
    onVisibleChanged: Tips.open += visible ? 1 : -1
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
    padding: 5
    margins: 6
    delegate: PMenuItem {}
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 90 } }
    contentItem: ListView {
        id: rows
        // The tip shared by the window's items (attached to an item, as ToolTip must be).
        function closeTip() { T.ToolTip.toolTip.close() }
        implicitHeight: contentHeight
        model: menu.contentModel
        interactive: false
        clip: true
        currentIndex: menu.currentIndex
    }
    background: Rectangle {
        color: Theme.surface
        radius: Theme.menuRadius
        border.width: 1
        border.color: Theme.borderStrong
    }
}
