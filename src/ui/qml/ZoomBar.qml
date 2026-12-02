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
    // The page shown; a click turns it into a field to type the page to go to.
    Item {
        visible: bar.preview.single
        width: 56
        height: 24
        anchors.verticalCenter: parent.verticalCenter
        UiText {
            objectName: "pageCounter"
            anchors.fill: parent
            visible: !field.visible
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: (bar.preview.shownPage + 1) + " / " + bar.preview.pageList.count
            color: Theme.muted
        }
        HoverHandler { id: counterHover; cursorShape: Qt.IBeamCursor }
        TapHandler { onTapped: field.begin() }
        ToolTip.visible: counterHover.hovered && !field.visible
        ToolTip.delay: 500
        ToolTip.text: "Go to a page: click and type its number"
        PTextField {
            id: field
            objectName: "pageField"
            anchors.fill: parent
            visible: false
            horizontalAlignment: Text.AlignHCenter
            placeholderText: String(bar.preview.shownPage + 1)
            validator: IntValidator { bottom: 1 }
            function begin() {
                text = ""
                visible = true
                forceActiveFocus()
            }
            // Enter goes to the page typed; Esc does not; either way the keyboard goes back.
            function finish(go) {
                if (go && text !== "")
                    bar.preview.showPage(parseInt(text) - 1) // looking: the cursor stays
                visible = false
                bar.preview.keysBack()
            }
            Keys.onReturnPressed: finish(true)
            Keys.onEnterPressed: finish(true)
            Keys.onEscapePressed: finish(false)
            onActiveFocusChanged: if (!activeFocus) visible = false
        }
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
