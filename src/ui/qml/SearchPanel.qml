pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Typstuff

// Searching every text file of the project, the file being edited first, and replacing: every
// match listed with what it becomes, each one ticked to be replaced or not, then one Replace.
Item {
    id: panel
    property bool active: false
    property string currentFile
    required property var editor // EditorPane: replacements go through its file's text
    property var hits: []
    property var counts: ({}) // matches per file
    onHitsChanged: current = -1
    // The match Enter went to last (-1: none yet).
    property int current: -1
    property bool replacing: false
    // The matches left out of the replace, as "path:position".
    property var skipped: ({})
    readonly property var options: ({ matchCase: caseToggle.checked, wholeWord: wordToggle.checked, everyMatch: replacing })
    onOptionsChanged: { skipped = ({}); searchTimer.restart() }
    // A match chosen: by a click, by Enter or Shift+Enter, or by F3 and Shift+F3 (keepKeys: the
    // field keeps the keyboard, so that Enter goes on to the next one rather than into the text).
    signal matchChosen(string path, int position, int length, bool keepKeys)
    function step(direction, keepKeys) {
        if (searchTimer.running)
            searchNow()
        if (hits.length === 0)
            return
        current = current < 0 ? (direction > 0 ? 0 : hits.length - 1) : (current + direction + hits.length) % hits.length
        const hit = hits[current]
        matchChosen(hit.path, hit.position, hit.matchLength, keepKeys !== false)
    }
    function searchNow() {
        searchTimer.stop()
        hits = Workspace.search(field.text, currentFile, options)
        counts = Workspace.searchCounts(field.text, options)
    }
    function keyOf(hit) { return hit.path + ":" + hit.position }
    // The matches as the files' counts have them (a line with two is one row, "×2"), and on how
    // many lines when that is fewer.
    function headline() {
        const total = Object.values(counts).reduce((sum, n) => sum + n, 0)
        if (hits.length === 0 || total === 0)
            return "No matches"
        const lines = hits.length < total && !replacing ? " on " + hits.length + " lines" : ""
        return total + (total === 1 ? " match" : " matches") + lines
    }
    function toggle(hit) {
        const s = Object.assign({}, skipped)
        if (s[keyOf(hit)])
            delete s[keyOf(hit)]
        else
            s[keyOf(hit)] = true
        skipped = s
    }
    readonly property var ticked: hits.filter(h => !skipped[keyOf(h)])
    // The ticked matches replaced, as edits that go to everyone (and can be undone in each file).
    // Ctrl+Z here undoes only this file's part: the toast says where the rest is undone.
    function replaceTicked() {
        const others = [...new Set(ticked.map(h => h.path).filter(p => p !== editor.path))]
        const count = editor.source.replaceMatches(ticked, field.text, replaceWith.text, options)
        skipped = ({})
        searchNow()
        editor.showToast((count === 1 ? "Replaced 1 match" : "Replaced " + count + " matches")
                         + (others.length === 0 ? "" : ". Those in " + others.join(", ")
                            + " are undone in " + (others.length === 1 ? "that file" : "each file") + ": open it, then Ctrl+Z"))
    }
    // The text changed (anyone's typing, an undo): the matches as they are now.
    readonly property Connections compiles: Connections {
        target: Workspace
        function onCompiled() { if (field.text.length > 0) searchTimer.restart() }
    }
    // Esc in the field: back to the text.
    signal dismissed()
    onActiveChanged: if (active) field.forceActiveFocus()
    onCurrentFileChanged: if (field.text.length > 0) searchTimer.restart()
    // Ctrl+Shift+F: into the field, with its text selected to type over; a query replaces it.
    function find(query) {
        if (query !== undefined && query !== "")
            field.text = query
        field.forceActiveFocus()
        Qt.callLater(field.selectAll) // after the focus change, which places the cursor
    }
    readonly property alias replaceField: replaceWith // for the app's tests
    readonly property alias searchField: field
    Timer { id: searchTimer; interval: 150; onTriggered: panel.searchNow() }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8
        RowLayout {
            UiText { text: "Search"; font.weight: Font.Medium; Layout.fillWidth: true }
            OptionToggle { id: caseToggle; text: "Aa"; tip: "Match case" }
            OptionToggle { id: wordToggle; text: "ab"; underlined: true; tip: "Whole word" }
            OptionToggle {
                id: replaceToggle; objectName: "replaceToggle"; text: "→"; tip: "Replace"; checked: panel.replacing
                onToggled: {
                    panel.replacing = checked
                    const next = checked ? replaceWith : field // the next thing to type
                    next.forceActiveFocus()
                }
            }
        }
        PTextField {
            id: field
            Layout.fillWidth: true
            implicitHeight: 28
            placeholderText: "Search the project"
            onTextChanged: { panel.skipped = ({}); searchTimer.restart() }
            Keys.onReturnPressed: event => panel.step((event.modifiers & Qt.ShiftModifier) ? -1 : 1)
            Keys.onEnterPressed: event => panel.step((event.modifiers & Qt.ShiftModifier) ? -1 : 1)
            Keys.onEscapePressed: panel.dismissed()
        }
        RowLayout {
            visible: panel.replacing
            PTextField {
                id: replaceWith
                Layout.fillWidth: true
                implicitHeight: 28
                placeholderText: "Replace with"
                Keys.onEscapePressed: panel.dismissed()
            }
            PButton {
                objectName: "replaceTicked"
                text: "Replace " + panel.ticked.length
                implicitHeight: 28
                enabled: panel.ticked.length > 0 && field.text !== ""
                onClicked: panel.replaceTicked()
            }
        }
        UiText {
            visible: field.text.length === 0
            text: "Finds text in every file of the project."
            color: Theme.faint
            font.pixelSize: Theme.small
        }
        SectionTitle {
            objectName: "searchHeadline"
            visible: field.text.length > 0
            text: panel.headline()
        }
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: panel.hits
            section.property: "path"
            section.delegate: UiText {
                required property string section
                readonly property int count: panel.counts[section] ?? 0
                text: section + " (" + count + ")" + (section === panel.currentFile ? "  ·  this file" : "")
                font.pixelSize: Theme.small
                color: Theme.muted
                topPadding: 8
                bottomPadding: 2
            }
            delegate: SearchHitRow {
                required property var modelData
                required property int index
                width: ListView.view.width
                hit: modelData
                current: index === panel.current
                replacing: panel.replacing
                replacement: replaceWith.text
                matchCase: caseToggle.checked
                ticked: !panel.skipped[panel.keyOf(modelData)]
                onTickToggled: panel.toggle(modelData)
                onChosen: {
                    panel.current = index
                    panel.matchChosen(modelData.path, modelData.position, modelData.matchLength, false)
                }
            }
        }
    }
}
