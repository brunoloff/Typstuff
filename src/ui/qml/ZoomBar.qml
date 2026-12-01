import QtQuick
import QtQuick.Controls
import PeerType

// Under the pages: back to the cursor, and the zoom.
Row {
    id: bar
    required property var preview // PreviewPane
    spacing: 4
    PButton {
        variant: "ghost"
        iconName: "currentLocation"
        implicitWidth: 28
        enabled: bar.preview.myCarets.length > 0 && Workspace.previewing === ""
        onClicked: bar.preview.sideRequested("page")
        Accessible.name: "Type on the pages, at the cursor"
        ToolTip.visible: hovered
        ToolTip.delay: 500
        ToolTip.text: "Type on the pages, at the cursor (Ctrl+Enter switches sides)"
    }
    // One page at a time: which, and back and on.
    Rectangle { visible: bar.preview.single; width: 1; height: 16; color: Theme.border; anchors.verticalCenter: parent.verticalCenter }
    PButton {
        visible: bar.preview.single
        variant: "ghost"; iconName: "chevronUp"; implicitWidth: 28
        enabled: bar.preview.shownPage > 0
        onClicked: bar.preview.showPage(bar.preview.shownPage - 1) // looking: the cursor stays
        Accessible.name: "Previous page"
    }
    UiText {
        objectName: "pageCounter"
        visible: bar.preview.single
        width: 56
        horizontalAlignment: Text.AlignHCenter
        anchors.verticalCenter: parent.verticalCenter
        text: (bar.preview.shownPage + 1) + " / " + bar.preview.pageList.count
        color: Theme.muted
    }
    PButton {
        visible: bar.preview.single
        variant: "ghost"; iconName: "chevronDown"; implicitWidth: 28
        enabled: bar.preview.shownPage < bar.preview.pageList.count - 1
        onClicked: bar.preview.showPage(bar.preview.shownPage + 1)
        Accessible.name: "Next page"
    }
    Rectangle { width: 1; height: 16; color: Theme.border; anchors.verticalCenter: parent.verticalCenter }
    PButton { variant: "ghost"; iconName: "minus"; implicitWidth: 28; onClicked: bar.preview.zoomBy(-1); Accessible.name: "Zoom out" }
    UiText {
        width: 48
        horizontalAlignment: Text.AlignHCenter
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(bar.preview.zoom * 100) + "%"
        color: Theme.muted
        TapHandler { onTapped: bar.preview.zoom = 1 }
    }
    PButton { variant: "ghost"; iconName: "plus"; implicitWidth: 28; onClicked: bar.preview.zoomBy(1); Accessible.name: "Zoom in" }
}
