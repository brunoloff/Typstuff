import QtQuick
import Typstuff

// The frame the preview's cards (link, call inspector, table strip, references, ...) share: in
// the dock along the bottom of the pages (dock set), shown while it is the dock's tool; or on
// the pages, under a place with a notch pointing at it, in the list's content so that it
// scrolls with them. What goes in it is its content, laid out at contentWidth.
Item {
    id: frame
    required property ListView list
    property bool open: false
    property int page: -1
    property real notchPt: 0 // where the notch points: x on the page, in points
    property real topPt: 0   // the card's top: y on the page, in points (under the line)
    property real preferredWidth: 460
    property color borderColor: Theme.borderStrong
    property Item dock: null  // the dock's tool area, where it goes instead
    property bool shown: true // in the dock: it is the tool shown
    default property alias content: inner.data
    readonly property real contentWidth: body.width - (dock ? 0 : 20)

    readonly property Item pageItem: open && page >= 0 ? list.itemAtIndex(page) : null
    readonly property real pageScale: pageItem ? pageItem.pageScale : 1 // qmllint disable missing-property
    readonly property real sheetX: pageItem ? pageItem.sheetItem.x : 0 // qmllint disable missing-property
    readonly property real sheetWidth: pageItem ? pageItem.sheetItem.width : 400 // qmllint disable missing-property
    readonly property real pageX: pageItem ? pageItem.x + sheetX : 0

    parent: dock ? dock : list.contentItem
    z: 10
    visible: open && (dock ? shown : pageItem !== null)
    width: dock ? dock.width : Math.max(220, Math.min(sheetWidth - 16, list.width - 16, preferredWidth))
    height: body.y + body.height
    // Inside the page and inside the view (the page may be wider than it).
    readonly property real leftmost: Math.max(pageX, list.contentX) + 8
    readonly property real rightmost: Math.min(pageX + sheetWidth, list.contentX + list.width) - width - 8
    x: dock ? 0 : Math.max(leftmost, Math.min(rightmost, pageX + notchPt * pageScale - 28))
    y: dock ? 0 : (pageItem ? pageItem.y : 0) + 1 + topPt * pageScale + 4
    readonly property real notchX: pageX + notchPt * pageScale - x

    // The notch: a square turned on its corner, half of it showing above the card.
    Rectangle {
        visible: !frame.dock
        x: Math.max(12, Math.min(frame.width - 22, frame.notchX - 5))
        y: 1
        width: 10
        height: 10
        rotation: 45
        color: Theme.surface
        border.width: 1
        border.color: frame.borderColor
    }
    Rectangle {
        id: body
        y: frame.dock ? 0 : 6
        width: parent.width
        height: inner.childrenRect.height + (frame.dock ? 2 : 14)
        radius: Theme.radius
        color: Theme.surface
        border.width: frame.dock ? 0 : 1
        border.color: frame.borderColor
        Item {
            id: inner
            x: frame.dock ? 0 : 10
            y: frame.dock ? 0 : 7
            width: frame.contentWidth
        }
    }
}
