pragma ComponentBehavior: Bound
import QtQuick
import Typstuff
import "TextPlaces.js" as TextPlaces

// Misspelt words in the source (Workspace.spelling, when the settings check spelling and a
// dictionary is installed): a wavy line under each in view, the text checked again a moment
// after it changes. The same words are marked on the pages (pageAreas) and offered corrections
// on a right click (wordAt), and gone to with F7 and Shift+F7 (step). When the text's language
// has no dictionary, it says so once (dictionaryMissing) for each language.
Item {
    id: spelling
    required property var area      // the source's text area (this item fills it)
    required property string path   // the file it shows
    required property Flickable flick
    readonly property bool on: Workspace.settings.spellCheck && Workspace.spelling.available
    property var words: []          // [{start, end}], in order
    property var pageAreas: []      // where they show on the pages: [{page, x, y, width, height}]
    property string checkedText: ""
    readonly property int mostOnPages: 300
    signal dictionaryMissing(string message)
    property var told: ({}) // the languages it said so for
    function tellMissing() {
        const missing = Workspace.spelling.missing
        if (!on || missing === "" || told[missing])
            return
        told[missing] = true
        dictionaryMissing("No " + missing.replace("_", "-") + " dictionary is installed: spelling uses "
                          + Workspace.spelling.language.replace("_", "-") + " (dictionaries in ~/.local/share/hunspell are found too)")
    }

    // The misspelt word at a position: {start, end, word}, or null.
    function wordAt(position) {
        const w = words.find(w => w.start <= position && position <= w.end)
        return w ? { start: w.start, end: w.end, word: area.getText(w.start, w.end) } : null
    }
    // F7 (1) and Shift+F7 (-1): the next or the previous misspelt word after (before) the
    // selection's start selected, round the text's end; said when there is none.
    signal noneMisspelt()
    function step(direction) {
        if (!on || words.length === 0) {
            noneMisspelt()
            return
        }
        const from = area.selectionStart
        const w = direction > 0 ? words.find(w => w.start > from) ?? words[0]
                                : words.filter(w => w.start < from).pop() ?? words[words.length - 1]
        area.select(w.start, w.end)
    }
    function recheck() {
        if (!on || path === "") {
            words = []
            placeOnPages()
            return
        }
        checkedText = area.text
        Workspace.spelling.check(path, checkedText)
    }
    // Placing a word asks the pages where its text is (a while for each, on a long document):
    // a few at a time between other events, so that typing does not wait for all of them after
    // each compile. The pages show them once all are placed.
    property var toPlace: []
    property var placed: []
    property int placedUpTo: 0
    readonly property int placedAtOnce: 25
    function placeOnPages() {
        toPlace = words.slice(0, mostOnPages)
        placed = []
        placedUpTo = 0
        placeSome()
    }
    function placeSome() {
        const areas = placed
        const end = Math.min(toPlace.length, placedUpTo + placedAtOnce)
        for (const w of toPlace.slice(placedUpTo, end))
            for (const a of Workspace.carets.areasOf(path, w.start, w.end))
                areas.push(a)
        placed = areas
        placedUpTo = end
        if (end < toPlace.length)
            placing.restart()
        else
            pageAreas = areas
    }
    // The words between the view's top and bottom (those under a wavy line).
    readonly property var shown: inView()
    function inView() {
        const top = flick.contentY - area.y
        const first = area.positionAt(0, top)
        const last = area.positionAt(area.width, top + flick.height)
        return words.filter(w => w.end >= first && w.start <= last)
    }

    onOnChanged: recheck()
    Component.onCompleted: later.restart()
    onPathChanged: { words = []; checkedText = ""; placing.stop(); later.restart() }
    Timer { id: later; interval: 500; onTriggered: if (spelling.area.text !== spelling.checkedText) spelling.recheck() }
    Timer { id: placing; interval: 0; onTriggered: spelling.placeSome() }
    // Until the text is checked again, its words are the old text's: those past a shorter
    // text's end go at once (their marks would ask where text is that is no longer there).
    function dropPastTheEnd() {
        if (words.length > 0 && words[words.length - 1].end > area.length)
            words = words.filter(w => w.end <= area.length)
    }
    Connections {
        target: spelling.area
        function onTextChanged() { spelling.dropPastTheEnd(); later.restart() }
    }
    Connections {
        target: Workspace.spelling
        function onChecked(path, misspelt) {
            if (path !== spelling.path || spelling.area.text !== spelling.checkedText)
                return // another file's, or a text since changed (its own check follows)
            spelling.words = misspelt
            spelling.placeOnPages()
        }
        function onWordsChanged() { spelling.recheck() }
        function onLanguageChanged() { spelling.tellMissing() }
    }
    Connections {
        target: Workspace
        function onCompiled() { if (spelling.words.length > 0) spelling.placeOnPages() }
        // Another project, its file perhaps of the same name: the words were the other text's.
        function onOpened() { spelling.words = []; spelling.checkedText = ""; placing.stop(); later.restart() }
    }

    Repeater {
        model: spelling.shown
        delegate: Wave {
            required property var modelData
            readonly property rect from: TextPlaces.rectOf(spelling.area, modelData.start)
            readonly property rect to: TextPlaces.rectOf(spelling.area, modelData.end)
            objectName: "spellingWave"
            visible: from.height > 0 && to.height > 0
            color: Qt.alpha(Theme.dangerText, 0.7)
            x: from.x
            y: from.y + from.height - 3
            width: Math.max(4, to.y === from.y ? to.x - from.x : spelling.area.width - from.x)
        }
    }
}
