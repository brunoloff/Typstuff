import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Templates as T
import Typstuff
import "ErrorHelp.js" as ErrorHelp
import "ErrorSteps.js" as ErrorSteps

// The compile's errors and warnings, over the status strip, each to go to or to ask the AI
// assistant to fix. One in a package's file (no call of the project to show it at) says which
// package, and is not gone to: a package's file is not opened.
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
            readonly property string hints: ErrorHelp.hints(modelData, Workspace.language.id) // the engine's, and what to do
            readonly property bool inPackage: ErrorSteps.inPackage(modelData.path)
            readonly property bool placed: modelData.path !== "" && !inPackage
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
                    UiText { text: row.inPackage ? "in " + row.modelData.path : row.placed ? row.modelData.path + ":" + row.modelData.line : ""; color: Theme.faint; font.pixelSize: Theme.small }
                    PButton {
                        visible: row.placed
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
            HoverHandler { id: hover; cursorShape: row.placed ? Qt.PointingHandCursor : Qt.ArrowCursor }
            TapHandler {
                onTapped: {
                    if (row.placed)
                        popup.chosen(row.modelData.path, row.modelData.start)
                    popup.close()
                }
            }
        }
    }
}
