import QtQuick
import Typstuff

// The panel beside the rail: files, outline, search, the document's style, history or the
// AI conversation.
Rectangle {
    id: side
    property string panel
    property string currentFile
    required property var editor // EditorPane, for the outline's, the style and AI panels
    signal fileChosen(string path, var position)
    signal searchDismissed()
    // A search match shown: its text selected; keepKeys when Enter in the field went to it.
    signal matchChosen(string path, int position, int length, bool keepKeys)
    color: Theme.background
    // F6: the keyboard to the panel shown, its first field or list (else the panel itself).
    function takeKeys() {
        const first = side.nextItemInFocusChain(true)
        let inside = false
        for (let i = first; i && !inside; i = i.parent)
            inside = i === side
        if (inside)
            first.forceActiveFocus()
        else
            side.forceActiveFocus()
    }

    FilesPanel {
        anchors.fill: parent
        visible: side.panel === "files"
        currentFile: side.currentFile
        onFileChosen: path => side.fileChosen(path, undefined)
        onNothingChanged: side.editor.showToast("No changes in the folder")
    }
    readonly property alias outlinePanel: outline // for the app's tests
    OutlinePanel {
        id: outline
        anchors.fill: parent
        visible: side.panel === "outline"
        editor: side.editor
        onPlaceChosen: (path, position) => side.fileChosen(path, position)
    }
    function find(query) { searchPanel.find(query) }
    SearchPanel {
        id: searchPanel
        anchors.fill: parent
        visible: side.panel === "search"
        active: visible
        currentFile: side.currentFile
        editor: side.editor
        onMatchChosen: (path, position, length, keepKeys) => side.matchChosen(path, position, length, keepKeys)
        onDismissed: side.searchDismissed()
    }
    readonly property alias stylePanel: style // for the app's tests
    readonly property alias searchPanelItem: searchPanel
    readonly property alias aiPanel: ai
    StylePanel {
        id: style
        anchors.fill: parent
        visible: side.panel === "style"
        editor: side.editor
    }
    HistoryPanel {
        anchors.fill: parent
        visible: side.panel === "history"
        currentFile: side.currentFile
    }
    AiPanel {
        id: ai
        anchors.fill: parent
        visible: side.panel === "ai"
        editor: side.editor
        currentFile: side.currentFile
        onPlaceChosen: (path, position) => side.fileChosen(path, position)
    }
}
