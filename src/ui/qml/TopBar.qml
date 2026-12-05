import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff

// The bar across the top: the name and menus, where you are (repository, branch, file and the
// section the cursor is in), the people in the session, Share, and the push badge.
Rectangle {
    id: bar
    property string currentFile
    property int cursorPosition: 0
    // The heading the cursor is under in the file being edited, shown after the file's name.
    readonly property string section: {
        let found = ""
        for (const e of Workspace.outline)
            if (e.kind === "heading" && e.path === currentFile && e.position <= cursorPosition)
                found = e.text
        return found
    }
    signal menuAction(string action)
    signal keysLeft() // a menu closed with the keyboard nowhere
    signal shareRequested()
    signal aiRequested(Item button)
    readonly property alias aiButton: aiButton // where the AI popover hangs from
    // One side at a time: which side shows, and a button beside Share to switch.
    property bool oneSide: false
    property bool sidebarOpen: true
    property string side: "source"
    signal sideSwitchRequested()
    signal badgeClicked(Item badge)
    signal badgeHovered(Item badge, bool on)
    // Back and forward through the places the editor has been (Alt+Left, Alt+Right).
    property bool canBack: false
    property bool canForward: false
    signal backRequested()
    signal forwardRequested()

    implicitHeight: 44
    // A menu by name (Alt and its letter, the palette): file, edit, view, insert, session, help.
    function openMenu(name) {
        const button = ({ file: fileButton, edit: editButton, view: viewButton, insert: insertButton,
                          session: sessionButton, help: helpButton })[name]
        if (button && !button.menu.visible)
            button.clicked()
    }
    // Left and Right in an open menu: the menu beside it, round from Help to File.
    function walk(from, direction) {
        const buttons = [fileButton, editButton, viewButton, insertButton, sessionButton, helpButton]
        from.walkTo(buttons[(buttons.indexOf(from) + direction + buttons.length) % buttons.length])
    }
    color: Theme.surface
    // Help → Keyboard shortcuts: read from these menus.
    ShortcutsDialog {
        id: shortcuts
        menus: [{ title: "File", menu: fileButton.menu }, { title: "Edit", menu: editButton.menu }, { title: "View", menu: viewButton.menu },
                { title: "Session", menu: sessionButton.menu }, { title: "Help", menu: helpButton.menu }]
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 12
        spacing: 2

        UiText { text: "typstuff"; font.weight: Font.Medium; Layout.rightMargin: 10 }
        MenuButton { id: fileButton; text: "File"; onKeysLeft: bar.keysLeft(); onNeighbourWanted: (from, d) => bar.walk(from, d); menu: FileMenu { onAction: a => bar.menuAction(a) } }
        MenuButton { id: editButton; text: "Edit"; onKeysLeft: bar.keysLeft(); onNeighbourWanted: (from, d) => bar.walk(from, d); menu: EditMenu { onAction: a => bar.menuAction(a) } }
        MenuButton { id: viewButton; text: "View"; onKeysLeft: bar.keysLeft(); onNeighbourWanted: (from, d) => bar.walk(from, d); menu: ViewMenu { sidebarOpen: bar.sidebarOpen; onAction: a => bar.menuAction(a) } }
        MenuButton { id: insertButton; text: "Insert"; onKeysLeft: bar.keysLeft(); onNeighbourWanted: (from, d) => bar.walk(from, d); menu: InsertMenu { objectName: "insertMenu"; onAction: a => bar.menuAction(a) } }
        MenuButton { id: sessionButton; text: "Session"; onKeysLeft: bar.keysLeft(); onNeighbourWanted: (from, d) => bar.walk(from, d); menu: SessionMenu { onAction: a => bar.menuAction(a) } }
        MenuButton { id: helpButton; text: "Help"; onKeysLeft: bar.keysLeft(); onNeighbourWanted: (from, d) => bar.walk(from, d); menu: HelpMenu { onAction: a => a === "shortcuts" ? shortcuts.open() : bar.menuAction(a) } }

        Item { Layout.fillWidth: true }

        PButton {
            objectName: "backButton"
            iconName: "arrowLeft"
            implicitWidth: implicitHeight
            enabled: bar.canBack
            onClicked: bar.backRequested()
            ToolTip.visible: hovered
            ToolTip.delay: 500
            ToolTip.text: "Back (Alt+Left)"
        }
        PButton {
            iconName: "arrowRight"
            implicitWidth: implicitHeight
            Layout.rightMargin: 8
            enabled: bar.canForward
            onClicked: bar.forwardRequested()
            ToolTip.visible: hovered
            ToolTip.delay: 500
            ToolTip.text: "Forward (Alt+Right)"
        }
        Row {
            spacing: 8
            Layout.maximumWidth: bar.width * 0.4
            Icon { name: "gitBranch"; size: 15; color: Theme.muted; anchors.verticalCenter: parent.verticalCenter; visible: Workspace.branch !== "" }
            UiText {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.muted
                text: Workspace.repositoryName + (Workspace.branch !== "" ? " / " + Workspace.branch : "") + "  ›"
            }
            UiText {
                anchors.verticalCenter: parent.verticalCenter
                text: bar.currentFile
                font.weight: Font.Medium
            }
            UiText {
                objectName: "cursorSection"
                visible: bar.section !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Math.max(60, bar.width * 0.4 - x))
                elide: Text.ElideRight
                color: Theme.muted
                text: "›  " + bar.section
            }
        }

        Item { Layout.fillWidth: true }

        Row {
            id: faces
            Layout.rightMargin: 8
            spacing: -6
            Repeater {
                model: Workspace.session.people
                delegate: Avatar {
                    required property var modelData
                    name: modelData.name
                    person: modelData.color
                    ringed: true
                    opacity: modelData.compatible ? 1 : 0.45
                    HoverHandler { id: faceHover }
                    ToolTip.visible: faceHover.hovered
                    ToolTip.text: modelData.name + (modelData.editing !== "" ? " · " + modelData.editing : "")
                }
            }
            Avatar {
                visible: Workspace.session.active
                name: Workspace.settings.shownName
                person: colorOfMe
                ringed: true
                property int colorOfMe: Workspace.session.myColor
            }
        }
        PButton {
            visible: bar.oneSide
            iconName: bar.side === "page" ? "code" : "fileText"
            implicitWidth: implicitHeight
            Layout.rightMargin: 4
            // The tip says what the next click does, so it hides after a click until the
            // pointer comes back.
            property bool tipShown: true
            onHoveredChanged: tipShown = true
            onClicked: {
                tipShown = false
                bar.sideSwitchRequested()
            }
            Accessible.name: bar.side === "page" ? "Show the source" : "Show the pages"
            ToolTip.visible: hovered && tipShown
            ToolTip.delay: 500
            ToolTip.text: (bar.side === "page" ? "Show the source" : "Show the pages") + " (Ctrl+Enter)"
        }
        ReloadButton { Layout.rightMargin: 4 }
        RecordButton { Layout.rightMargin: 4 }
        PButton {
            text: "Share"
            iconName: Workspace.session.active ? "users" : ""
            onClicked: bar.shareRequested()
            Layout.rightMargin: 4
        }
        PButton {
            id: aiButton
            objectName: "aiButton"
            text: "AI"
            iconName: "sparkles"
            onClicked: bar.aiRequested(aiButton)
            Layout.rightMargin: 8
        }
        SaveIcon {
            id: badge
            objectName: "saveIcon"
            onClicked: bar.badgeClicked(badge)
            onHoveredChanged: bar.badgeHovered(badge, hovered)
        }
    }
    Hairline { anchors.bottom: parent.bottom; width: parent.width }
}
