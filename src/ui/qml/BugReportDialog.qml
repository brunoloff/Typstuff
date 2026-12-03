import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Typstuff

// "Report bug": after a recording stops, what went wrong in the person's words, what was
// recorded, and where the report will be kept. Save writes it; Discard (or closing) drops it.
PDialog {
    id: dialog
    objectName: "bugReportDialog"
    readonly property var bugs: Workspace.bugs
    readonly property var summary: bugs.summary
    // For the app's tests.
    readonly property alias messageField: message
    title: "Report bug"
    subtitle: "What went wrong, and what did you expect instead?"
    cardWidth: 500
    closePolicy: T.Popup.NoAutoClose
    onOpened: message.forceActiveFocus()
    onClosed: if (bugs.pending && !bugs.saving) bugs.discard()

    function save() { bugs.save(message.text) }
    function describe(s) {
        const seconds = (s.durationMs / 1000).toFixed(1)
        const files = s.files.length > 0 ? s.files.join(", ") : "none"
        return (s.durationMs > 0 ? "Recorded " + seconds + " s: " : "A snapshot of now: ") + s.events + " events"
               + (s.droppedEvents > 0 ? " (" + s.droppedEvents + " more left out)" : "")
               + ", " + s.screenshots + " screenshots, " + s.logLines + " log lines. Files: " + files + "."
               + (s.stoppedBecause !== "" ? " Stopped because " + s.stoppedBecause + "." : "")
    }

    Connections {
        target: dialog.bugs
        function onSaved(path) {
            message.text = ""
            dialog.close()
            Workspace.notify("Bug report saved in " + path)
        }
        function onFailed(error) { Workspace.notify("The bug report could not be saved: " + error) }
    }

    T.TextArea {
        id: message
        Layout.fillWidth: true
        Layout.preferredHeight: 120
        padding: 10
        wrapMode: TextEdit.Wrap
        font.family: Theme.sansFont
        font.pixelSize: Theme.body
        color: Theme.ink
        selectionColor: Theme.accentBg
        selectedTextColor: Theme.ink
        placeholderText: "I pressed Down at the end of the table and the cursor jumped to the top…"
        placeholderTextColor: Theme.faint
        background: Rectangle {
            radius: Theme.radius
            color: Theme.surface
            border.width: message.activeFocus ? 2 : 1
            border.color: message.activeFocus ? Theme.accent : Theme.borderStrong
        }
    }
    UiText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        font.pixelSize: Theme.small
        color: Theme.muted
        text: dialog.describe(dialog.summary)
    }
    UiText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        font.pixelSize: Theme.small
        color: Theme.faint
        text: "The report stays on this computer, in " + dialog.bugs.folder
              + ". It holds the project's text, the keys and clicks, the log and screenshots; nothing is sent."
    }
    RowLayout {
        Layout.fillWidth: true
        PButton { text: "Show reports"; variant: "ghost"; onClicked: dialog.bugs.showFolder() }
        Item { Layout.fillWidth: true }
        PButton { objectName: "discardButton"; text: "Discard"; enabled: !dialog.bugs.saving; onClicked: dialog.close() }
        PButton { objectName: "saveButton"; text: dialog.bugs.saving ? "Saving…" : "Save"; variant: "primary"; enabled: !dialog.bugs.saving; onClicked: dialog.save() }
    }
}
