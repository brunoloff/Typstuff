pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff
import "AiText.js" as AiText

// An AI question's thread in its card (AiCard), oldest first, as the AI panel shows its
// conversation: the questions in bubbles on the right, the answers (Typst, drawn as Markdown:
// AiText.js) beside a sparkle on the left.
// A long thread scrolls, its latest in view.
Flickable {
    id: list
    required property var parts // the call's parts: questions and answers, alternating
    property string language: "typst" // the request's file's: its answers' markup
    implicitHeight: Math.min(column.implicitHeight, 200)
    contentHeight: column.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    onContentHeightChanged: contentY = Math.max(0, contentHeight - height)
    ScrollBar.vertical: ScrollBar { policy: list.contentHeight > list.height + 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff }

    Column {
        id: column
        width: list.width - 10
        spacing: 8
        Repeater {
            model: list.parts
            delegate: Item {
                id: part
                required property string modelData
                required property int index
                readonly property bool question: index % 2 === 0
                width: column.width
                implicitHeight: question ? bubble.height : answer.implicitHeight
                Rectangle {
                    id: bubble
                    visible: part.question
                    anchors.right: parent.right
                    width: Math.min(parent.width * 0.85, asked.implicitWidth + 20)
                    height: asked.implicitHeight + 12
                    radius: Theme.cardRadius
                    color: Theme.accentBg
                    UiText {
                        id: asked
                        x: 10
                        y: 6
                        width: bubble.width - 20
                        text: part.modelData
                        color: Theme.accentText
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                }
                RowLayout {
                    id: answer
                    visible: !part.question
                    width: parent.width
                    spacing: 8
                    Icon { name: "sparkles"; size: 14; color: Theme.syntaxFunction; Layout.alignment: Qt.AlignTop; Layout.topMargin: 2 }
                    TextEdit {
                        objectName: part.question ? "" : "aiAnswer"
                        Layout.fillWidth: true
                        text: AiText.markdown(part.modelData, list.language)
                        textFormat: TextEdit.MarkdownText
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.Wrap
                        font.family: Theme.sansFont
                        font.pixelSize: Theme.body
                        color: Theme.ink
                        selectionColor: Theme.accentBg
                        selectedTextColor: Theme.ink
                    }
                }
            }
        }
    }
}
