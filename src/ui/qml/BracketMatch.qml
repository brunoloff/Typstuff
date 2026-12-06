import QtQuick
import Typstuff
import "TextPlaces.js" as TextPlaces

// The bracket by the cursor ((, [ or {, and their closing ones) and the one it pairs with,
// marked as code editors do (a light fill and an outline): the one just before the cursor, else
// just after it. One with no partner is marked in red. The search reaches 20 000 characters, so long files stay quick.
Item {
    id: match
    objectName: "bracketMatch"
    required property TextEdit area
    property bool active: true
    // The bracket's position and its partner's; just the one when it has none; empty.
    property var pair: []

    readonly property string opening: "([{"
    readonly property string closing: ")]}"
    function bracketAt(t, p) { return p >= 0 && p < t.length && (opening + closing).indexOf(t[p]) >= 0 }
    function find() {
        const t = area.text
        const at = area.cursorPosition
        const p = bracketAt(t, at - 1) ? at - 1 : bracketAt(t, at) ? at : -1
        if (p < 0 || area.selectionStart !== area.selectionEnd) {
            pair = []
            return
        }
        const open = opening.indexOf(t[p])
        const step = open >= 0 ? 1 : -1
        const partner = open >= 0 ? closing[open] : opening[closing.indexOf(t[p])]
        let depth = 0
        for (let q = p, n = 0; q >= 0 && q < t.length && n < 20000; q += step, ++n) {
            if (t[q] === t[p])
                ++depth
            else if (t[q] === partner && --depth === 0) {
                pair = [p, q]
                return
            }
        }
        pair = [p]
    }
    readonly property Connections follow: Connections {
        target: match.area
        function onCursorPositionChanged() { Qt.callLater(match.find) }
        // The pair goes at once: until find runs, its positions are the old text's (past the
        // end of a shorter one).
        function onTextChanged() { match.pair = []; Qt.callLater(match.find) }
        function onSelectionStartChanged() { Qt.callLater(match.find) }
    }

    Repeater {
        model: match.active ? match.pair : []
        delegate: Rectangle {
            id: box
            required property int modelData
            readonly property rect here: TextPlaces.rectOf(match.area, modelData)
            readonly property rect next: TextPlaces.rectOf(match.area, modelData + 1)
            x: here.x - 1
            y: here.y
            width: (next.y === here.y ? next.x - here.x : 8) + 2
            height: here.height
            radius: 2
            visible: here.height > 0
            readonly property color tone: match.pair.length === 2 ? Theme.accent : Theme.dangerText
            color: Qt.alpha(tone, 0.16) // over the text: light enough for the bracket to show through
            border.width: 1
            border.color: Qt.alpha(tone, 0.7)
        }
    }
}
