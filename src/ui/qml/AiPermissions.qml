pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Typstuff

// What the assistant asks permission for (docs/ai.md, "Permissions"): reading a file outside the
// project, running a command…, each with Allow and Deny. The run waits until it is answered.
ColumnLayout {
    id: list
    readonly property var asked: Workspace.ai.permissions
    visible: asked.length > 0
    spacing: 6

    Repeater {
        model: list.asked
        delegate: Rectangle {
            id: request
            objectName: "aiPermission"
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: column.implicitHeight + 16
            radius: Theme.cardRadius
            color: Theme.warningBg
            border.width: 1
            border.color: Theme.warningBorder
            ColumnLayout {
                id: column
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6
                RowLayout {
                    spacing: 6
                    Icon { name: "alertTriangle"; size: 14; color: Theme.warningText }
                    UiText { text: "The assistant asks to"; color: Theme.warningText; font.pixelSize: Theme.small; font.weight: Font.Medium }
                }
                UiText {
                    objectName: "aiPermissionText"
                    Layout.fillWidth: true
                    text: request.modelData.text
                    font.family: Theme.monoFont
                    font.pixelSize: Theme.small
                    wrapMode: Text.WrapAnywhere
                    elide: Text.ElideNone
                    maximumLineCount: 6
                }
                RowLayout {
                    spacing: 6
                    PButton {
                        objectName: "aiAllow"
                        variant: "primary"
                        iconName: "check"
                        text: "Allow"
                        onClicked: Workspace.ai.allow(request.modelData.id)
                    }
                    PButton {
                        objectName: "aiDeny"
                        iconName: "x"
                        text: "Deny"
                        onClicked: Workspace.ai.deny(request.modelData.id)
                    }
                }
            }
        }
    }
}
