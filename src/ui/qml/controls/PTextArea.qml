import QtQuick
import QtQuick.Templates as T
import Typstuff

// A field whose text wraps: hairline border and accent ring as PTextField's, growing with its
// text up to maxLines lines, then scrolling. Enter is `accepted` (no new line), Esc `escaped`.
FocusScope {
    id: field
    property alias text: area.text
    property alias placeholderText: area.placeholderText
    property alias cursorPosition: area.cursorPosition
    property int maxLines: 4
    signal accepted()
    signal escaped()
    function selectAll() { area.selectAll() }

    readonly property real lineHeight: fontMetrics.lineSpacing
    implicitWidth: 200
    implicitHeight: Math.min(area.implicitHeight, maxLines * lineHeight + area.topPadding + area.bottomPadding)
    FontMetrics { id: fontMetrics; font: area.font }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.surface
        border.width: area.activeFocus ? 2 : 1
        border.color: area.activeFocus ? Theme.accent : Theme.borderStrong
    }
    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        T.TextArea.flickable: T.TextArea {
            id: area
            focus: true
            wrapMode: TextEdit.Wrap
            implicitHeight: Math.max(contentHeight, placeholder.implicitHeight) + topPadding + bottomPadding
            topPadding: 5
            bottomPadding: 5
            leftPadding: 10
            rightPadding: 10
            font.family: Theme.sansFont
            font.pixelSize: Theme.body
            color: Theme.ink
            placeholderTextColor: Theme.faint
            selectionColor: Theme.accentBg
            selectedTextColor: Theme.ink
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    field.accepted()
                else if (event.key === Qt.Key_Escape)
                    field.escaped()
                else
                    return
                event.accepted = true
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
