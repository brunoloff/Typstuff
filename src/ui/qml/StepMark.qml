import QtQuick
import QtQuick.Controls
import PeerType

// Where a slide's step starts on its page (#pause, #uncover, #only): the step's number, so that
// a step that shows nothing of itself is seen before it is deleted. It sits just outside the
// page's left edge, clear of the paragraphs' drag handle (inside the page); the steps starting
// at one height share one mark ("2,4"). Steps a slide asks for past its pages (place.past: how
// many it has) are marked apart, as a warning: they never show.
Rectangle {
    id: mark
    objectName: "stepMark"
    required property var place // {page, x, y, number, numbers, label, past}
    readonly property bool past: place.past !== undefined
    required property real pageScale
    x: -width - 3
    y: place.y * pageScale
    width: label.implicitWidth + 8
    height: 13
    radius: 6.5
    color: past ? Theme.warningBg : Theme.accentBg
    border.width: 1
    border.color: past ? Theme.warningBorder : Theme.accent
    opacity: 0.9
    UiText {
        id: label
        anchors.centerIn: parent
        text: mark.place.label + (mark.past ? "?" : "")
        font.pixelSize: 9
        color: mark.past ? Theme.warningText : Theme.accentText
    }
    HoverHandler { id: hover }
    ToolTip.visible: hover.hovered
    ToolTip.delay: 300
    ToolTip.text: past ? pastTip
                  : (mark.place.numbers.length === 1 ? "Shows from step " + mark.place.number
                     : "Here steps " + mark.place.numbers.join(", ") + " start") + " of this slide (#pause, #uncover or #only)"
    readonly property string pastTip: past ? (mark.place.numbers.length === 1 ? "Step " + mark.place.number : "Steps " + mark.place.numbers.join(", "))
        + " never show: the slide has " + mark.place.past + (mark.place.past === 1 ? " step" : " steps") + ". typslides counts"
        + " the #pause lines and the #uncover and #only at the slide's top level, not those inside another:"
        + " give the slide subslides: " + mark.place.numbers[mark.place.numbers.length - 1] + " (#slide(subslides: …))" : ""
}
