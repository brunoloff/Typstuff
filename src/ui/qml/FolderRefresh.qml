import QtQuick
import PeerType

// The folder read again when the window comes back to the front, as the Files panel's refresh
// does, for what other programs did meanwhile (a PDF exported, a picture saved). A moment
// later, and not again within a few seconds, so that going through windows reads it once.
QtObject {
    id: refresh
    required property Window window
    property double last: 0 // when it was read last (ms)
    readonly property int spacing: 5000

    function run() {
        if (!Workspace.isOpen || Date.now() - last < spacing)
            return
        last = Date.now()
        Workspace.rescanFolder()
    }
    readonly property Timer timer: Timer { interval: 600; onTriggered: refresh.run() }
    readonly property Connections focus: Connections {
        target: refresh.window
        function onActiveChanged() {
            if (refresh.window.active)
                refresh.timer.restart()
            else
                refresh.timer.stop()
        }
    }
}
