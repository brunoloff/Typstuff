pragma ComponentBehavior: Bound
import QtQuick
import PeerType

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
    Hairline { anchors.bottom: parent.bottom; width: parent.width }
}
