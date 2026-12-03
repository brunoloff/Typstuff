import QtQuick
import Typstuff

// The line between the side panel and the text, dragged to make the panel wider or narrower.
// Files, Outline, Search, Style and History share the one width, kept in the settings once the
// drag ends (the AI conversation is never narrower than 320).
Rectangle {
    id: resizer
    required property Item panel // the side panel, whose width a drag starts from
    // The width the panel takes: the one being dragged to, else the one kept.
    readonly property int panelWidth: grip.pressed ? live : Workspace.settings.sidePanelWidth
    property int live: 0
    readonly property int narrowest: 180
    readonly property int widest: 480
    implicitWidth: 1
    color: grip.containsMouse || grip.pressed ? Theme.borderStrong : Theme.border

    MouseArea {
        id: grip
        objectName: "panelResizer"
        x: -3
        width: 7 // easier to grab than 1 px
        height: parent.height
        hoverEnabled: true
        cursorShape: Qt.SplitHCursor
        property real startX: 0
        property int startWidth: 0
        onPressed: mouse => {
            startX = mapToItem(null, mouse.x, 0).x
            startWidth = resizer.panel.width
            resizer.live = startWidth
        }
        onPositionChanged: mouse => {
            if (pressed) {
                const moved = mapToItem(null, mouse.x, 0).x - startX
                resizer.live = Math.max(resizer.narrowest, Math.min(resizer.widest, Math.round(startWidth + moved)))
            }
        }
        onReleased: Workspace.settings.sidePanelWidth = resizer.live
    }
}
