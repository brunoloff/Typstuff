import QtQuick
import QtQuick.Controls
import Typstuff

// Where a slide's step starts on its page (#pause, #uncover, #only): the step's number, so that
// a step that shows nothing of itself is seen before it is deleted. It sits just outside the
// page's left edge, clear of the paragraphs' drag handle (inside the page); the steps starting
// at one height share one mark ("2,4"). Steps a slide asks for past its pages (place.past: how
// many it has) are marked apart, as a warning: they never show; and so are the pages a typslides
// slide's `subslides:` makes past its steps (place.extra: how many, "+2"). A click on such a mark
// with an offer (SlideCount.offer; the pages' mouse area, PageMouse, sends it as `taken`)
// writes, changes or takes away the slide's `subslides:`.
Rectangle {
    id: mark
    objectName: "stepMark"
    required property var place // {page, x, y, number, numbers, label, past, extra, offer}
    readonly property bool past: place.past !== undefined
    readonly property bool extra: place.extra !== undefined
    readonly property bool offers: place.offer !== undefined
    signal taken()
    required property real pageScale
    x: -width - 3
    y: place.y * pageScale
    width: label.implicitWidth + 8
    height: 13
    radius: 6.5
    color: past || extra ? Theme.warningBg : Theme.accentBg
    border.width: 1
    border.color: past || extra ? Theme.warningBorder : Theme.accent
    opacity: 0.9
    UiText {
        id: label
        anchors.centerIn: parent
        text: mark.place.label + (mark.past ? "?" : "")
        font.pixelSize: 9
        color: mark.past || mark.extra ? Theme.warningText : Theme.accentText
    }
    HoverHandler { id: hover }
    ToolTip.visible: hover.hovered
    ToolTip.delay: 300
    ToolTip.text: extra ? extraTip : past ? pastTip + offerTip
                  : (mark.place.numbers.length === 1 ? "Shows from step " + mark.place.number
                     : "Here steps " + mark.place.numbers.join(", ") + " start") + " of this slide (#pause, #uncover or #only)"
    readonly property string pastTip: past ? (mark.place.numbers.length === 1 ? "Step " + mark.place.number : "Steps " + mark.place.numbers.join(", "))
        + " never show: the slide has " + mark.place.past + (mark.place.past === 1 ? " step" : " steps") + ". typslides counts"
        + " the #pause lines and the #uncover and #only at the slide's top level, not those inside another:"
        + " give the slide subslides: " + mark.place.numbers[mark.place.numbers.length - 1] + " (#slide(subslides: …))" : ""
    readonly property string offerTip: offers ? ". Click to show all " + mark.place.offer.count + " steps (writes subslides: " + mark.place.offer.count + ")" : ""
    readonly property string extraTip: extra ? "The slide's subslides: " + mark.place.offer.now + " makes " + mark.place.extra
        + (mark.place.extra === 1 ? " page" : " pages") + " more than its steps (" + mark.place.offer.count + "): they repeat its last step. Click: "
        + (mark.place.offer.remove ? "take subslides: away" : "subslides: " + mark.place.offer.count) : ""
}
