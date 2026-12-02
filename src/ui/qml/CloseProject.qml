import QtQuick
import QtQuick.Layouts
import PeerType

// File → Close project. Closing saves (and commits and pushes first when the settings say so,
// as quitting does); edits it would leave uncommitted are confirmed first: they stay in the
// files and the safety copy, out of the project's history until a later save.
PDialog {
    id: dialog
    title: "Close the project?"
    subtitle: "Edits by " + Workspace.scribe.unpushedAuthors.join(", ") + " are saved in the files"
              + " but not committed" + (Workspace.scribe.status === "conflicts" ? " (the conflicts must be resolved first)" : "")
              + ". They stay out of the project's history until it is opened and saved again (Ctrl+S)."

    // Whether closing now leaves edits uncommitted.
    function leavesEdits() {
        const status = Workspace.scribe.status
        if (status === "local" || Workspace.scribe.unpushedAuthors.length === 0)
            return false
        return !Workspace.settings.pushOnQuit || status === "conflicts" || status === "failed"
    }
    function ask() {
        if (leavesEdits())
            open()
        else
            Workspace.closeProject()
    }

    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        PButton { text: "Cancel"; onClicked: dialog.close() }
        PButton {
            objectName: "closeAnyway"
            text: "Close"
            variant: "primary"
            onClicked: { dialog.close(); Workspace.closeProject() }
        }
    }
}
