import QtQuick
import QtQuick.Controls
import Typstuff

// One marker of a call that draws nothing, on its page: an arrow (what it is said on hover),
// darker while the cursor is in it.
Rectangle {
    id: marker
    objectName: "spacerMarker"
    required property var place // {page, x, y, start, name}
    required property real pageScale
    property bool current: false
    x: place.x * pageScale
    y: place.y * pageScale
    width: label.implicitWidth + 8
    height: 13
    radius: 3
    color: current ? Theme.accentBg : Theme.neutral
    border.width: 1
    border.color: current ? Theme.accent : Theme.borderStrong
    opacity: 0.9
    UiText {
        id: label
        anchors.centerIn: parent
        text: ({ v: "↕", h: "↔", pagebreak: "⤓", colbreak: "⤓" })[marker.place.name] || marker.place.name
        font.pixelSize: 9
        color: marker.current ? Theme.accentText : Theme.muted
    }
    // What it stands for, on hover, beside it at its height (not over the lines below).
    HoverHandler { id: hover }
    ToolTip {
        objectName: "markerTip"
        visible: hover.hovered
        delay: 300
        x: marker.width + 6
        y: (marker.height - height) / 2
        width: Math.min(implicitWidth, 280) // wrapped, to stay beside it
        text: ({ v: "Vertical space (#v)", h: "Horizontal space (#h)",
                 pagebreak: "Page break (#pagebreak)", colbreak: "Column break (#colbreak)" })[marker.place.name]
              + " — invisible on the page. Click to put the cursor on it; its settings show below."
    }
}
