import QtQuick
import QtQuick.Controls
import PeerType

// Where a slide's step starts on its page (#pause, #uncover, #only), in the margin: the step's
// number, so that a step that shows nothing of itself is seen before it is deleted.
Rectangle {
    id: mark
    required property var place // {page, x, y, number}
    required property real pageScale
    x: place.x * pageScale
    y: place.y * pageScale
    width: label.implicitWidth + 8
    height: 13
    radius: 6.5
    color: Theme.accentBg
    border.width: 1
    border.color: Theme.accent
    opacity: 0.9
    UiText {
        id: label
        anchors.centerIn: parent
        text: mark.place.number
        font.pixelSize: 9
        color: Theme.accentText
    }
    HoverHandler { id: hover }
    ToolTip.visible: hover.hovered
    ToolTip.delay: 300
    ToolTip.text: "Shows from step " + mark.place.number + " of this slide (#pause, #uncover or #only)"
}
