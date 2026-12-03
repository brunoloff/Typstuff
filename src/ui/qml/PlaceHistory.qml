import QtQuick
import Typstuff

// Where the editor has been, for going back and forward: each jump (to another file, a search
// result, a definition, a reference, an outline entry) is a place, in order, as in a browser.
// Going back and then jumping somewhere new drops the places ahead. Kept while the project is
// open.
QtObject {
    id: history
    property var places: []    // [{file, position}], oldest first
    property int index: -1     // the place the editor is at
    readonly property bool canBack: index > 0
    readonly property bool canForward: index >= 0 && index < places.length - 1
    signal go(string file, int position)

    function same(a, b) { return a && b && a.file === b.file && a.position === b.position }
    // A jump from `from` (where the editor is now) to `to`.
    function jumped(from, to) {
        if (same(from, to) || from.file === "")
            return
        const kept = places.slice(0, index + 1)
        const last = kept[kept.length - 1]
        if (last && last.file === from.file && last.line === from.line)
            kept[kept.length - 1] = from // still there (moved along its line)
        else
            kept.push(from)
        kept.push(to)
        places = kept.slice(-100)
        index = places.length - 1
    }
    // Back (-1) or forward (1) by `steps`, from `here` (remembered for coming back).
    function step(direction, steps, here) {
        const target = index + direction * (steps || 1)
        if (target < 0 || target >= places.length)
            return
        const updated = places.slice()
        if (index >= 0 && here && updated[index].file === here.file)
            updated[index] = here
        places = updated
        index = target
        go(places[index].file, places[index].position)
    }
    function clear() { places = []; index = -1 }

    readonly property Connections projects: Connections {
        target: Workspace
        function onOpened() { history.clear() }
    }
}
