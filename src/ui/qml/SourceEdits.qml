pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import Typstuff
import "TextPlaces.js" as TextPlaces

// The AI assistant's proposed edits in the source (docs/ai.md, "The conversation"), as tracked
// changes: the text an edit would replace tinted in the assistant's purple, and while the cursor
// is in it, a card under its first line with the text before and after, Accept and Reject.
Item {
    id: marks
    required property var area    // the source's text area (this item fills it)
    required property string path // the file it shows
    required property bool active // the source is the side being typed in

    // The edits of this file, where their text is now: [{edit, start, end}].
    readonly property var ranges: Workspace.ai.edits.filter(e => e.path === path).map(e => {
        const start = area.text.indexOf(e.oldText)
        return { edit: e, start: start, end: start + e.oldText.length }
    }).filter(r => r.start >= 0)
    // The one the cursor is in, if any.
    readonly property var current: {
        const cursor = area.cursorPosition
        return active ? ranges.find(r => r.start <= cursor && cursor <= r.end) : undefined
    }

    Repeater {
        model: marks.ranges
        // The stretch, line by line: the first line from its start, the lines between whole, the
        // last line to its end.
        delegate: Item {
            id: mark
            required property var modelData
            readonly property rect from: TextPlaces.rectOf(marks.area, modelData.start)
            readonly property rect to: TextPlaces.rectOf(marks.area, modelData.end)
            readonly property bool oneLine: from.y === to.y
            readonly property real leftEdge: marks.area.leftPadding
            readonly property real rightEdge: marks.area.width - marks.area.rightPadding
            readonly property color tint: Qt.rgba(0.33, 0.29, 0.72, 0.13)
            Rectangle {
                objectName: "aiEditMark"
                x: mark.from.x
                y: mark.from.y
                width: (mark.oneLine ? mark.to.x : mark.rightEdge) - mark.from.x
                height: mark.from.height
                color: mark.tint
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1.5; color: Theme.syntaxFunction }
            }
            Rectangle {
                visible: !mark.oneLine && mark.to.y > mark.from.y + mark.from.height
                x: mark.leftEdge
                y: mark.from.y + mark.from.height
                width: mark.rightEdge - mark.leftEdge
                height: mark.to.y - y
                color: mark.tint
            }
            Rectangle {
                visible: !mark.oneLine
                x: mark.leftEdge
                y: mark.to.y
                width: mark.to.x - mark.leftEdge
                height: mark.to.height
                color: mark.tint
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1.5; color: Theme.syntaxFunction }
            }
        }
    }

    T.Popup {
        id: card
        objectName: "aiEditCard"
        visible: marks.current !== undefined
        readonly property rect line: marks.current ? TextPlaces.rectOf(marks.area, marks.current.end) : Qt.rect(0, 0, 0, 0)
        x: Math.max(0, Math.min(TextPlaces.rectOf(marks.area, marks.current ? marks.current.start : 0).x - 12,
                                marks.area.width - width - 8))
        y: line.y + line.height + 4
        width: Math.min(420, marks.area.width - 16)
        implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
        padding: 10
        focus: false
        closePolicy: T.Popup.NoAutoClose
        background: Rectangle {
            color: Theme.surface
            radius: Theme.menuRadius
            border.width: 1
            border.color: Theme.borderStrong
        }
        contentItem: AiEditCard {
            path: marks.current ? marks.current.edit.path : ""
            line: marks.current ? marks.current.edit.line : 0
            oldText: marks.current ? marks.current.edit.oldText : ""
            newText: marks.current ? marks.current.edit.newText : ""
            pending: true
            onAccepted: Workspace.ai.acceptEdit(marks.current.edit.id)
            onRejected: Workspace.ai.rejectEdit(marks.current.edit.id)
        }
    }
}
