import QtQuick
import PeerType

// Ctrl+S (File → Save and push) does more than save, so the first one in a project says what it
// did once it is done: "Saved and pushed to origin", "Saved and committed" in a repository
// without a remote, "Saved" in a folder without git; or that the commit or push failed, or
// waits for conflicts.
QtObject {
    id: notice
    required property var editor // EditorPane, for the toast
    property bool told: false    // said once in this project
    property bool waiting: false // a save's outcome is still to come

    function save() {
        Workspace.saveAndPush()
        if (told)
            return
        waiting = true
        Qt.callLater(check)
    }
    // What a save came to, from the scribe's status; "" while it is on its way.
    function words(status, hasRemote) {
        switch (status) {
        case "local": return "Saved"
        case "pushed": return hasRemote ? "Saved and pushed to origin" : "Saved and committed"
        case "failed": return "Saved, but the " + (hasRemote ? "push" : "commit")
                              + " failed: the save icon at the top says why"
        case "conflicts": return "Saved; committing waits until the conflicts are resolved"
        default: return ""
        }
    }
    function check() {
        const said = waiting && !Workspace.scribe.busy ? words(Workspace.scribe.status, Workspace.scribe.hasRemote) : ""
        if (said === "")
            return
        waiting = false
        told = true
        editor.showToast(said)
    }

    readonly property Connections scribe: Connections {
        target: Workspace.scribe
        function onStatusChanged() { notice.check() }
        function onChanged() { notice.check() } // busy no more
    }
    readonly property Connections projects: Connections {
        target: Workspace
        function onOpened() { notice.told = false; notice.waiting = false }
    }
}
