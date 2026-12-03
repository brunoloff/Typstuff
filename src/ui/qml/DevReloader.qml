import QtQuick
import Typstuff

// A development build reloading itself when built again (docs/bug-reports.md, "Reloading a new
// build"): what the window shows goes to the new build, which shows it the same once the project
// has opened at its place (the selection, both scroll positions, the zoom, the side panel and
// the window's size).
Item {
    id: reloader
    required property var window
    required property var editor
    required property var preview
    property var reload: Workspace.reload // the app's tests give one of their own
    readonly property var restored: reload.restored

    Connections {
        target: reloader.reload
        function onViewWanted() {
            reloader.window.rememberPlace() // where the project opens next
            reloader.reload.view = {
                file: reloader.window.currentFile,
                cursor: reloader.editor.cursorPosition,
                anchor: reloader.editor.anchorPosition,
                side: reloader.window.cursorSide,
                editorScrollY: reloader.editor.flick ? reloader.editor.flick.contentY : 0,
                pagesScrollY: reloader.preview.pageList.contentY,
                pagesZoom: reloader.preview.zoom,
                panel: reloader.window.panel,
                sidebarOpen: reloader.window.sidebarOpen,
                width: reloader.window.width,
                height: reloader.window.height,
                maximized: reloader.window.visibility === Window.Maximized
            }
        }
    }
    Component.onCompleted: {
        if (restored.width === undefined)
            return
        window.width = restored.width
        window.height = restored.height
        if (restored.maximized)
            window.showMaximized()
    }
    Connections {
        target: Workspace
        enabled: reloader.restored.file !== undefined
        function onOpened() { Qt.callLater(reloader.openedAgain) } // after the window's own
    }
    function openedAgain() {
        window.panel = restored.panel
        window.sidebarOpen = restored.sidebarOpen
        preview.zoom = restored.pagesZoom
        placed.start()
    }
    // Once the project is at its place (my caret on the pages, which the window then shows):
    // the selection, the side, and where each side was scrolled to.
    Timer {
        id: placed
        interval: 100
        repeat: true
        property int tries: 0
        onTriggered: {
            const here = Workspace.carets.carets.some(c => c.mine) && !reloader.window.showPlaceWhenPlaced
            if (!here && ++tries < 100)
                return
            stop()
            if (reloader.window.currentFile === reloader.restored.file)
                reloader.editor.select(reloader.restored.anchor, reloader.restored.cursor)
            reloader.window.setCursorSide(reloader.restored.side)
            scrolled.start()
        }
    }
    Timer {
        id: scrolled
        interval: 300
        onTriggered: {
            if (reloader.editor.flick)
                reloader.editor.flick.contentY = reloader.restored.editorScrollY
            reloader.preview.pageList.contentY = reloader.restored.pagesScrollY
        }
    }
}
