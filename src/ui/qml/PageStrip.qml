pragma ComponentBehavior: Bound
import QtQuick
import Typstuff

// One page at a time: the pages' thumbnails in a strip above them (View → Page thumbnails), the
// page shown outlined; a click shows that page (looking: the cursor stays). Thumbnails are drawn
// small by the pages' image provider, only for those the strip comes to.
Rectangle {
    id: strip
    required property var preview // PreviewPane
    readonly property bool shown: preview.single && Workspace.settings.pageStrip && preview.pageList.count > 0
    readonly property alias list: list
    visible: shown
    implicitHeight: shown ? 84 : 0
    color: Theme.surface

    // Scrolls the thumbnails sideways by `pixels` (positive: back towards the first), within the ends.
    function scrollBy(pixels) {
        const lowest = list.originX - list.leftMargin
        const highest = list.originX + list.contentWidth + list.rightMargin - list.width
        list.contentX = Math.max(lowest, Math.min(list.contentX - pixels, Math.max(lowest, highest)))
    }

    ListView {
        id: list
        objectName: "pageStrip"
        anchors.fill: parent
        anchors.topMargin: 8
        anchors.bottomMargin: 9
        orientation: ListView.Horizontal
        spacing: 8
        leftMargin: 10
        rightMargin: 10
        clip: true
        model: strip.visible ? Workspace.pages : null
        currentIndex: strip.preview.shownPage
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Rectangle {
            id: thumb
            required property int index
            required property real widthPt
            required property real heightPt
            required property string pageKey
            readonly property bool current: index === strip.preview.shownPage
            objectName: "thumb:" + index
            height: list.height
            width: height * widthPt / Math.max(1, heightPt)
            color: "white"
            border.width: current ? 2 : 1
            border.color: current ? Theme.accent : Theme.border
            Image {
                anchors.fill: parent
                anchors.margins: thumb.border.width
                asynchronous: true
                cache: false
                smooth: true
                sourceSize.width: Math.round(width * Screen.devicePixelRatio)
                source: width > 0 ? "image://pages/" + thumb.pageKey + "/" + thumb.index : ""
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: strip.preview.showPage(thumb.index) }
        }
    }
    // The wheel turns pages as over the page itself, a notch a page (Shift: five, sent sideways
    // by some systems), counted in notches: some systems' wheels also send small pixel steps. A
    // sideways swipe alone scrolls the strip. Over the list, as the pages' own wheel is: a handler
    // inside the list sees no wheel on some systems.
    MouseArea {
        anchors.fill: list
        acceptedButtons: Qt.NoButton // clicks go on to the thumbnails
        onWheel: wheel => strip.wheeled(wheel)
    }
    function wheeled(wheel) {
        const fast = (wheel.modifiers & Qt.ShiftModifier) !== 0
        const dy = wheel.angleDelta.y / 120
        const dx = wheel.angleDelta.x / 120
        if (dy === 0 && !fast)
            scrollBy(wheel.pixelDelta.x !== 0 ? wheel.pixelDelta.x : dx * 120)
        else
            preview.pageMouseArea.turn(dy !== 0 ? dy : dx, fast ? 5 : 1)
    }
    Hairline { anchors.bottom: parent.bottom; width: parent.width }
}
