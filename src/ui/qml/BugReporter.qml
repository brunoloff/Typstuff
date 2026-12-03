import QtQuick
import QtQuick.Window
import Typstuff

// Bug reports in the main window (docs/bug-reports.md): tells the recorder what the interface
// shows (recorded as it changes) and, when asked, where the cursor and the scroll positions
// are; Ctrl+Shift+B starts and stops a recording; the Report bug dialog opens when one stops.
Item {
    id: reporter
    required property var window
    required property var editor
    required property var preview
    readonly property var bugs: Workspace.bugs

    Binding {
        target: reporter.bugs
        property: "view"
        value: ({
            file: reporter.window.currentFile,
            side: reporter.window.cursorSide,
            panel: reporter.window.panel,
            sidebarOpen: reporter.window.sidebarOpen,
            layout: Workspace.settings.pagesWindow ? "windows" : Workspace.settings.oneSide ? "one side" : "side by side",
            pagesZoom: reporter.preview.zoom,
            editorFontSize: Workspace.settings.editorFontSize,
            previewingCommit: Workspace.previewing,
            windowWidth: reporter.window.width,
            windowHeight: reporter.window.height,
            devicePixelRatio: reporter.window.Screen.devicePixelRatio
        })
    }
    Connections {
        target: reporter.bugs
        function onDetailWanted() {
            reporter.bugs.detail = {
                cursor: reporter.editor.cursorPosition,
                anchor: reporter.editor.anchorPosition,
                editorScrollY: reporter.editor.flick ? reporter.editor.flick.contentY : 0,
                pagesScrollY: reporter.preview.pageList.contentY,
                activeFocus: reporter.window.activeFocusItem ? String(reporter.window.activeFocusItem) : ""
            }
        }
        function onStateChanged() {
            if (reporter.bugs.pending && !dialog.opened)
                dialog.open()
        }
    }
    Shortcut {
        context: Qt.ApplicationShortcut
        sequence: "Ctrl+Shift+B"
        enabled: Workspace.settings.bugReports && !reporter.bugs.pending && !reporter.bugs.saving
        onActivated: reporter.bugs.recording ? reporter.bugs.stop() : reporter.bugs.start()
    }
    BugReportDialog { id: dialog }
}
