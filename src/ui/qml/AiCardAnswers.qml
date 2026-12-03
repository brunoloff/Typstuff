pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff

// The answers to an AI request in its card (AiCard), oldest first, each under who said it; a
// long thread scrolls, its latest in view.
Flickable {
    id: list
    required property var answers  // the call's parts after the request's own
    required property var speaker  // function(index): who said the part
    implicitHeight: Math.min(column.implicitHeight, 160)
    contentHeight: column.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    onContentHeightChanged: contentY = Math.max(0, contentHeight - height)
    ScrollBar.vertical: ScrollBar { policy: list.contentHeight > list.height ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded }

    ColumnLayout {
        id: column
        width: list.width - 10
        spacing: 6
        Repeater {
            model: list.answers
            delegate: ColumnLayout {
                id: entry
                required property string modelData
                required property int index
                Layout.fillWidth: true
                spacing: 1
                UiText {
                    text: list.speaker(entry.index)
                    color: "#534AB7"
                    font.pixelSize: Theme.small
                    font.weight: Font.Medium
                }
                UiText {
                    objectName: "aiAnswer"
                    Layout.fillWidth: true
                    text: entry.modelData
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
        }
    }
}
