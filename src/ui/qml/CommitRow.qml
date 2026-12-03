import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff

// One commit in the history: its author's dot (or a merge icon), what it did, and its hash; or
// several saves in a row with one message, counted. Hovering shows the title in full.
Rectangle {
    id: row
    required property var modelData
    objectName: "commitRow"
    readonly property bool selected: Workspace.history.selected.hash === modelData.hash
    implicitHeight: content.implicitHeight + 10
    radius: Theme.rowRadius
    color: selected ? Theme.accentBg : hover.hovered ? Theme.hover : "transparent"

    RowLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 5
        anchors.leftMargin: 6
        spacing: 7
        Item {
            Layout.preferredWidth: 14
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: 2
            implicitHeight: 14
            Rectangle {
                visible: !row.modelData.merge
                anchors.centerIn: parent
                width: 8; height: 8; radius: 4
                color: Theme.personColor(row.modelData.color)
            }
            Icon { visible: row.modelData.merge; anchors.centerIn: parent; name: "gitMerge"; size: 14; color: row.selected ? Theme.accentText : Theme.muted }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            UiText {
                Layout.fillWidth: true
                text: row.modelData.merge ? row.modelData.subject : row.modelData.author + " · " + row.modelData.subject
                color: row.selected ? Theme.accentText : Theme.ink
            }
            UiText {
                Layout.fillWidth: true
                font.pixelSize: Theme.caption
                color: row.selected ? Theme.accentText : Theme.faint
                text: row.modelData.short + " · "
                      + (row.modelData.repeats > 1 ? row.modelData.repeats + " saves · " : "")
                      + (row.modelData.merge ? "scribe " + row.modelData.committer
                         : !row.modelData.byScribe ? "pushed with git"
                         : "+" + row.modelData.added + " −" + row.modelData.removed)
            }
        }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    ToolTip {
        objectName: "commitTip"
        visible: hover.hovered
        delay: 500
        x: 12 // under the row from its start, in the window (centred, it ran off its left edge)
        y: row.height + 2
        text: row.modelData.subject + (row.modelData.repeats > 1 ? "\n" + row.modelData.repeats
                                       + " saves in a row with this message, shown together" : "")
    }
    TapHandler {
        onTapped: {
            Workspace.history.select(row.modelData.hash)
            Workspace.previewCommit(row.modelData.hash)
        }
    }
}
