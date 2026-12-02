import QtQuick
import QtQuick.Controls
import PeerType

// Where a slide's step starts on its page (#pause, #uncover, #only): the step's number, so that
// a step that shows nothing of itself is seen before it is deleted. It sits just outside the
// page's left edge, clear of the paragraphs' drag handle (inside the page); the steps starting
// at one height share one mark ("2,4").
Rectangle {
    id: mark
    objectName: "stepMark"
    required property var place // {page, x, y, number, numbers, label}
    required property real pageScale
    x: -width - 3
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
        text: mark.place.label
        font.pixelSize: 9
        color: Theme.accentText
    }
    HoverHandler { id: hover }
    ToolTip.visible: hover.hovered
    ToolTip.delay: 300
    ToolTip.text: (mark.place.numbers.length === 1 ? "Shows from step " + mark.place.number
                   : "Here steps " + mark.place.numbers.join(", ") + " start") + " of this slide (#pause, #uncover or #only)"
}
