import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Templates as T
import PeerType
import "ErrorHelp.js" as ErrorHelp

// The compile's errors and warnings, over the status strip, each to go to or to ask the AI
// assistant to fix.
T.Popup {
    id: popup
    signal chosen(string path, int position)
    padding: 6
    implicitHeight: Math.min(320, list.contentHeight + 12)
    // Nothing left to show (the errors fixed while it was open): it goes.
    readonly property bool empty: Workspace.diagnostics.length === 0
    onEmptyChanged: if (empty) close()
    background: Rectangle { color: Theme.surface; radius: Theme.menuRadius; border.width: 1; border.color: Theme.borderStrong }
    contentItem: ListView {
        id: list
        clip: true
        model: Workspace.diagnostics
        delegate: Rectangle {
            id: row
            required property var modelData
            readonly property string hints: ErrorHelp.hints(modelData) // Typst's, and what to do
            width: ListView.view.width
            height: column.implicitHeight + 10
            radius: Theme.rowRadius
            color: hover.hovered ? Theme.hover : "transparent"
            ColumnLayout {
                id: column
                x: 8
                width: parent.width - 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                RowLayout {
                    spacing: 6
                    Icon { name: row.modelData.error ? "alertCircle" : "alertTriangle"; size: 14; color: row.modelData.error ? Theme.dangerText : Theme.warningText }
                    UiText { text: row.modelData.message; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
                    UiText { text: row.modelData.path !== "" ? row.modelData.path + ":" + row.modelData.line : ""; color: Theme.faint; font.pixelSize: Theme.small }
                    PButton {
                        visible: row.modelData.path !== ""
                        variant: "ghost"
                        iconName: "sparkles"
                        implicitHeight: 22
                        ToolTip.visible: hovered
                        ToolTip.text: "Ask AI to fix"
                        onClicked: {
                            window.askAiToFix(row.modelData, row.modelData.message
                                              + (row.hints !== "" ? " Hint: " + row.hints : ""))
                            popup.close()
                        }
                    }
                }
                UiText {
                    visible: row.hints !== ""
                    text: "Hint: " + row.hints
                    color: Theme.muted
                    font.pixelSize: Theme.small
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    Layout.fillWidth: true
                    Layout.leftMargin: 20
                }
            }
            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                onTapped: {
                    if (row.modelData.path !== "")
                        popup.chosen(row.modelData.path, row.modelData.start)
                    popup.close()
                }
            }
        }
    }
}
