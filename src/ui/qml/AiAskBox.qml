import QtQuick
import QtQuick.Templates as T
import PeerType

// The AI panel's box (docs/ai.md, "The conversation"): it grows with what is written, up to a
// few lines, then scrolls. Enter sends; Shift+Enter starts a new line.
Rectangle {
    id: box
    property alias text: area.text
    property alias placeholderText: area.placeholderText
    readonly property alias editing: area.activeFocus
    signal submitted()
    function edit() {
        area.forceActiveFocus()
        area.cursorPosition = area.length
    }
    implicitHeight: Math.min(area.implicitHeight, 132)
    radius: Theme.radius
    color: Theme.surface
    border.width: area.activeFocus ? 2 : 1
    border.color: area.activeFocus ? Theme.accent : Theme.borderStrong

    Flickable {
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        T.TextArea.flickable: T.TextArea {
            id: area
            objectName: "aiAsk"
            wrapMode: TextEdit.Wrap
            implicitHeight: Math.max(contentHeight, placeholder.implicitHeight) + topPadding + bottomPadding
            padding: 8
            leftPadding: 10
            rightPadding: 10
            font.family: Theme.sansFont
            font.pixelSize: Theme.body
            color: Theme.ink
            placeholderTextColor: Theme.faint
            selectionColor: Theme.accentBg
            selectedTextColor: Theme.ink
            Keys.onPressed: event => {
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                    box.submitted()
                    event.accepted = true
                }
            }
            Text {
                id: placeholder
                x: area.leftPadding
                y: area.topPadding
                visible: area.text === "" && !area.preeditText
                text: area.placeholderText
                color: area.placeholderTextColor
                font: area.font
            }
        }
    }
}
