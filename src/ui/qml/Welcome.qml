import QtQuick
import QtQuick.Layouts
import Typstuff

// Before a project is open: the ways in (a new project, a folder, a clone, a shared session),
// and the projects opened lately.
Rectangle {
    id: welcome
    color: Theme.background
    signal openRequested()
    signal cloneRequested()
    signal joinRequested()
    signal newProjectRequested()

    component Action: Card {
        id: action
        property string iconName
        property string title
        property string detail
        signal pressed()
        // Equal widths whatever their text, which wraps; as tall as the tallest card's text.
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.fillHeight: true
        implicitHeight: Math.max(92, content.implicitHeight + 2 * content.anchors.margins)
        color: hover.hovered ? Theme.hover : Theme.surface
        ColumnLayout {
            id: content
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 14
            spacing: 2
            Icon { name: action.iconName; size: 20 }
            UiText {
                objectName: "title"
                text: action.title
                font.weight: Font.Medium
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                Layout.topMargin: 6
            }
            UiText {
                objectName: "detail"
                text: action.detail
                color: Theme.muted
                font.pixelSize: Theme.small
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: action.pressed() }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(640, parent.width - 64)
        spacing: 0
        RowLayout {
            spacing: 10
            Logo { id: logo; inkHeight: 34 }
            // The version, small, its foot on the wordmark's baseline.
            UiText {
                objectName: "welcomeVersion"
                text: Workspace.updater.version
                color: Theme.muted
                font.pixelSize: Theme.small
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: logo.inkHeight * 0.22
            }
        }
        UiText {
            text: "Write " + (Workspace.latexEngine ? "Typst or LaTeX" : "Typst") + " together, peer to peer. Your projects stay plain git repositories."
            color: Theme.muted
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            Layout.topMargin: 10
            Layout.bottomMargin: 22
        }
        RowLayout {
            objectName: "welcomeActions"
            Layout.fillWidth: true
            spacing: 12
            Action { objectName: "newProject"; iconName: "filePlus"; title: "New project"; detail: Workspace.latexEngine ? "A Typst document or a LaTeX article" : "A Typst document"; onPressed: welcome.newProjectRequested() }
            Action { iconName: "folderOpen"; title: "Open folder"; detail: "A checkout on this computer"; onPressed: welcome.openRequested() }
            Action { iconName: "download"; title: "Clone repository"; detail: "From a URL, then open it"; onPressed: welcome.cloneRequested() }
            Action { iconName: "usersPlus"; title: "Join with a code"; detail: "Someone shared a session"; onPressed: welcome.joinRequested() }
        }
        UiText { text: "Recent"; font.weight: Font.Medium; Layout.topMargin: 24; Layout.bottomMargin: 8; visible: Workspace.recents.length > 0 }
        Card {
            visible: Workspace.recents.length > 0
            Layout.fillWidth: true
            implicitHeight: recentList.implicitHeight
            clip: true
            ColumnLayout {
                id: recentList
                width: parent.width
                spacing: 0
                Repeater {
                    model: Workspace.recents
                    delegate: Rectangle {
                        id: recent
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        implicitHeight: 52
                        color: hover.hovered ? Theme.hover : "transparent"
                        radius: Theme.cardRadius
                        Hairline { visible: recent.index > 0; width: parent.width }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            spacing: 10
                            Icon { name: "fileText"; size: 17 }
                            ColumnLayout {
                                spacing: 1
                                Layout.fillWidth: true
                                UiText { text: recent.modelData.name }
                                UiText { text: recent.modelData.shown + (recent.modelData.repository ? "" : " · not a repository"); color: Theme.faint; font.pixelSize: Theme.small; Layout.fillWidth: true }
                            }
                            Row {
                                spacing: 5
                                visible: recent.modelData.repository
                                Icon { name: "gitBranch"; size: 14; color: Theme.muted; anchors.verticalCenter: parent.verticalCenter }
                                UiText { text: recent.modelData.branch + " · " + recent.modelData.detail; font.pixelSize: Theme.small; color: Theme.muted; anchors.verticalCenter: parent.verticalCenter }
                            }
                            UiText { visible: !recent.modelData.repository; text: "Saves to folder only"; font.pixelSize: Theme.small; color: Theme.faint }
                            Rectangle { visible: recent.modelData.shared; Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4; color: Theme.personMid[1]; Accessible.name: "Shared" }
                        }
                        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: Workspace.openFolder(recent.modelData.path) }
                        TapHandler { acceptedButtons: Qt.RightButton; onTapped: Workspace.forgetRecent(recent.modelData.path) }
                    }
                }
            }
        }
    }
    // The version, and updates.
    UpdateStatus {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        width: Math.min(640, parent.width - 64)
    }

}
