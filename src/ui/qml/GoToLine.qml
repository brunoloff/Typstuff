import QtQuick
import QtQuick.Layouts
import Typstuff

// Go to a line of the source (Ctrl+G while the source is the active side; on the pages Ctrl+G
// goes to a page, ZoomBar's): a small box over the source's top right corner, where the line's
// number is typed. Enter takes the cursor to the start of that line (the last for a number past
// it) and brings it into view; Esc leaves the cursor where it was. Either way the keyboard goes
// back to the text.
Rectangle {
    id: box
    objectName: "goToLine"
    required property var editor // EditorPane
    property bool opened: false
    readonly property alias field: field // for the app's tests
    property int lineCount: 1 // the text's, as the box opened

    function open() {
        field.text = ""
        lineCount = editor.textRange(0, editor.length).split("\n").length
        opened = true
        field.forceActiveFocus()
    }
    function close() {
        opened = false
        editor.forceEditorFocus()
    }
    // The start of a line (from 1), past the last: the last's.
    function lineStart(line) {
        const text = editor.textRange(0, editor.length)
        let at = 0
        for (let n = 1; n < line; ++n) {
            const next = text.indexOf("\n", at)
            if (next < 0)
                break
            at = next + 1
        }
        return at
    }
    function go() {
        const line = parseInt(field.text)
        close()
        if (isNaN(line))
            return
        editor.setCursor(lineStart(Math.max(1, line)))
        editor.ensureCursorVisible(3)
    }

    Shortcut {
        context: Qt.ApplicationShortcut
        sequence: "Ctrl+G"
        enabled: box.editor.side === "source" && box.editor.path !== ""
        onActivated: box.open()
    }

    visible: opened
    parent: editor
    z: 5
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: 6
    anchors.rightMargin: 18 // clear of the scroll bar
    width: row.implicitWidth + 12
    height: row.implicitHeight + 12
    radius: Theme.radius
    color: Theme.surface
    border.width: 1
    border.color: Theme.borderStrong

    MouseArea { anchors.fill: parent } // clicks on the box stay off the text under it
    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6
        UiText { text: "Go to line"; color: Theme.muted; font.pixelSize: Theme.small }
        PTextField {
            id: field
            objectName: "lineField"
            implicitWidth: 110
            implicitHeight: 26
            mono: true
            placeholderText: "1–" + box.lineCount
            validator: IntValidator { bottom: 1 }
            Keys.onReturnPressed: box.go()
            Keys.onEnterPressed: box.go()
            Keys.onEscapePressed: box.close()
            // Clicked away: closed, the cursor where it was.
            onActiveFocusChanged: if (!activeFocus) box.opened = false
        }
    }
}
