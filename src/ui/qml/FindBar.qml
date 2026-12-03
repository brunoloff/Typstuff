import QtQuick
import QtQuick.Layouts
import Typstuff

// Find in the file, and replace (Ctrl+F, Ctrl+H): a bar over the source's top right corner.
// Enter and Shift+Enter (or F3 and Shift+F3) go to the next match and the one before, each
// selected in the source; Esc closes it from any of its controls and gives the keyboard back to
// the text. Tab goes from the query to "Replace with" (its text selected to type over), then to
// the buttons. The matches are marked in the source and on the pages.
Rectangle {
    id: bar
    objectName: "findBar"
    required property var editor // EditorPane
    property bool opened: false
    property bool replaceShown: false
    readonly property FindMatches finder: FindMatches {
        editor: bar.editor
        active: bar.opened
        query: findField.text
        matchCase: caseToggle.checked
        wholeWord: wordToggle.checked
    }
    readonly property alias findField: findField // for the app's tests
    readonly property alias replaceField: replaceField

    // Opens with the selection (on one line) as the query, its first match the selection itself.
    // Replacing, the keyboard goes to "Replace with" only for that new query: an earlier search's
    // is left selected in its field, to type over.
    function open(withReplace) {
        const selected = editor.selectedText
        const fresh = selected !== "" && selected.indexOf("\n") < 0 && selected.indexOf("\u2029") < 0
        finder.origin = editor.selectionStart
        if (fresh)
            findField.text = selected
        replaceShown = withReplace
        opened = true
        const field = withReplace && fresh ? replaceField : findField
        field.forceActiveFocus()
        field.selectAll()
        finder.refresh(finder.origin)
    }
    function close() {
        opened = false
        editor.forceEditorFocus()
    }
    function step(direction) { finder.step(direction) }
    // Replaces the current match and goes on to the next.
    function replaceOne() {
        const m = finder.matches[finder.current]
        if (m === undefined)
            return
        editor.source.replaceMatches([{ path: editor.path, position: m.start }], findField.text,
                                     replaceField.text, finder.options)
        finder.refresh(m.start + replaceField.text.length)
        finder.show()
    }
    function replaceAll() {
        const all = finder.matches.map(m => ({ path: editor.path, position: m.start }))
        const count = editor.source.replaceMatches(all, findField.text, replaceField.text, finder.options)
        finder.refresh(0)
        editor.showToast(count === 1 ? "Replaced 1 match" : "Replaced " + count + " matches")
    }

    visible: opened
    parent: editor
    z: 5
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: 6
    anchors.rightMargin: 18 // clear of the scroll bar
    width: Math.min(440, parent.width - 24)
    height: column.implicitHeight + 12
    radius: Theme.radius
    color: Theme.surface
    border.width: 1
    border.color: Theme.borderStrong

    MouseArea { anchors.fill: parent } // clicks on the bar stay off the text under it
    // Esc from any control of the bar (the fields and the buttons Tab reaches).
    Keys.onEscapePressed: close()
    SourceFindMarks {
        parent: bar.editor.textArea
        anchors.fill: parent
        area: bar.editor.textArea
        flick: bar.editor.flick
        finder: bar.finder
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: 6
        spacing: 6
        RowLayout {
            spacing: 4
            FormatButton {
                iconName: bar.replaceShown ? "chevronDown" : "chevronRight"
                tip: "Replace (Ctrl+H)"
                implicitWidth: 22
                onClicked: bar.replaceShown = !bar.replaceShown
            }
            PTextField {
                id: findField
                objectName: "findField"
                Layout.fillWidth: true
                implicitHeight: 26
                mono: true
                placeholderText: "Find in the file"
                Keys.onReturnPressed: event => bar.step((event.modifiers & Qt.ShiftModifier) ? -1 : 1)
                Keys.onEnterPressed: event => bar.step((event.modifiers & Qt.ShiftModifier) ? -1 : 1)
                KeyNavigation.tab: bar.replaceShown ? replaceField : null
            }
            UiText {
                objectName: "findCount"
                Layout.minimumWidth: 64
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.small
                color: bar.finder.matches.length === 0 && findField.text !== "" ? Theme.dangerText : Theme.faint
                text: findField.text === "" ? "" : bar.finder.matches.length === 0 ? "No matches"
                    : (bar.finder.current + 1) + " of " + bar.finder.matches.length + (bar.finder.matches.length >= 1000 ? "+" : "")
            }
            OptionToggle { id: caseToggle; text: "Aa"; tip: "Match case" }
            OptionToggle { id: wordToggle; text: "ab"; underlined: true; tip: "Whole word" }
            FormatButton { iconName: "chevronUp"; tip: "Previous match (Shift+Enter, Shift+F3)"; implicitWidth: 24; onClicked: bar.step(-1) }
            FormatButton { iconName: "chevronDown"; tip: "Next match (Enter, F3)"; implicitWidth: 24; onClicked: bar.step(1) }
            FormatButton { iconName: "x"; tip: "Close (Esc)"; implicitWidth: 24; onClicked: bar.close() }
        }
        RowLayout {
            visible: bar.replaceShown
            spacing: 4
            Item { implicitWidth: 22 }
            PTextField {
                id: replaceField
                objectName: "replaceField"
                Layout.fillWidth: true
                implicitHeight: 26
                mono: true
                placeholderText: "Replace with"
                Keys.onReturnPressed: bar.replaceOne()
                Keys.onEnterPressed: bar.replaceOne()
                KeyNavigation.backtab: findField
                KeyNavigation.tab: replaceButton
                // Typing replaces what was last replaced with (kept from an earlier search).
                onActiveFocusChanged: if (activeFocus) selectAll()
            }
            PButton { id: replaceButton; objectName: "replaceOneButton"; text: "Replace"; implicitHeight: 26; enabled: bar.finder.current >= 0; onClicked: bar.replaceOne() }
            PButton { text: "All"; implicitHeight: 26; enabled: bar.finder.matches.length > 0; onClicked: bar.replaceAll() }
        }
    }
}
