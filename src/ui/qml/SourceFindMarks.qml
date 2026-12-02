pragma ComponentBehavior: Bound
import QtQuick
import PeerType
import "TextPlaces.js" as TextPlaces

// The find bar's matches marked in the source text, the current one stronger. Only those in
// view are drawn, so that a thousand matches in a long file cost nothing out of sight.
Item {
    id: marks
    objectName: "sourceFindMarks"
    required property TextEdit area
    required property Flickable flick
    required property FindMatches finder

    // The text positions in view (a line's worth around it).
    readonly property int firstShown: area.positionAt(0, flick.contentY - 20)
    readonly property int lastShown: area.positionAt(area.width, flick.contentY + flick.height + 20)
    readonly property var shown: finder.matches.map((m, i) => ({ start: m.start, end: m.end, index: i }))
                                               .filter(m => m.end >= firstShown && m.start <= lastShown)

    Repeater {
        model: marks.finder.active ? marks.shown : []
        delegate: Rectangle {
            required property var modelData
            readonly property rect here: TextPlaces.rectOf(marks.area, modelData.start)
            readonly property rect there: TextPlaces.rectOf(marks.area, modelData.end)
            readonly property bool current: modelData.index === marks.finder.current
            x: here.x
            y: here.y
            // A match wrapped onto the next line: marked to the end of its first line.
            width: Math.max(2, there.y === here.y ? there.x - here.x : marks.area.width - here.x)
            height: here.height
            radius: 2
            color: Qt.alpha(Theme.warningBorder, current ? 0.55 : 0.25)
            border.width: current ? 1 : 0
            border.color: Theme.warningText
        }
    }
}
