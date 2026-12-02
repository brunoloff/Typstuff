import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import PeerType

// The column of panel icons on the left, with Settings at the bottom. F6 brings the keyboard
// here (takeKeys): Up and Down go along the buttons, Enter or Space chooses, each button ringed
// while it has the keyboard.
Rectangle {
    id: rail
    property string current
    signal chosen(string name)
    signal settingsRequested()
    implicitWidth: Theme.railWidth
    color: Theme.surface

    component RailButton: Rectangle {
        id: button
        property string iconName
        property string panel
        property string tip
        signal pressed()
        width: 32
        height: 32
        radius: Theme.radius
        Layout.alignment: Qt.AlignHCenter
        color: rail.current === panel ? Theme.neutral : hover.hovered ? Theme.hover : "transparent"
        border.width: activeFocus ? 2 : 0
        border.color: Theme.accent
        activeFocusOnTab: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
                button.pressed()
            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down)
                button.nextItemInFocusChain(event.key === Qt.Key_Down).forceActiveFocus()
            else
                return
            event.accepted = true
        }
        Icon {
            anchors.centerIn: parent
            name: button.iconName
            size: 18
            color: rail.current === button.panel ? Theme.ink : Theme.muted
        }
        // Once clicked, its tip has said what it needed to: it goes until the mouse comes back.
        property bool used: false
        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (!hovered) button.used = false }
        TapHandler { onTapped: { button.used = true; button.pressed() } }
        ToolTip.visible: hover.hovered && !used
        ToolTip.delay: 500
        ToolTip.text: tip
        Accessible.role: Accessible.Button
        Accessible.name: tip
    }

    // The keyboard to the button of the panel shown, else the first.
    function takeKeys() {
        const shown = buttons.children.find(b => b.panel !== undefined && b.panel === rail.current)
        const target = shown || filesButton
        target.forceActiveFocus()
    }

    ColumnLayout {
        id: buttons
        anchors.fill: parent
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        spacing: 6
        RailButton { id: filesButton; objectName: "rail:files"; iconName: "files"; panel: "files"; tip: "Files"; onPressed: rail.chosen(panel) }
        RailButton { iconName: "listTree"; panel: "outline"; tip: "Outline"; onPressed: rail.chosen(panel) }
        RailButton { iconName: "search"; panel: "search"; tip: "Search the project"; onPressed: rail.chosen(panel) }
        RailButton { iconName: "palette"; panel: "style"; tip: "Document style"; onPressed: rail.chosen(panel) }
        RailButton { iconName: "history"; panel: "history"; tip: "History"; onPressed: rail.chosen(panel) }
        RailButton { iconName: "sparkles"; panel: "ai"; tip: "AI assistant"; onPressed: rail.chosen(panel) }
        Item { Layout.fillHeight: true }
        RailButton { iconName: "settings"; panel: "settings"; tip: "Settings"; onPressed: rail.settingsRequested() }
    }
}
