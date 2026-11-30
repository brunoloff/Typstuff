import QtQuick
import QtQuick.Templates as T
import PeerType

// Ctrl+Tab: the files last open in the editor, the current one first, the previous one chosen.
// Ctrl+Tab goes down the list and Ctrl+Shift+Tab up; letting go of Ctrl opens the chosen file,
// Esc keeps the current one.
T.Popup {
    id: switcher
    required property string current // the file open in the editor
    // Where the text cursor is ({x, y, height} in the overlay), or null to open in the middle.
    property var cursorRect: () => null
    property var files: []           // most recently open first: the current one, then before
    property int chosen: 0
    signal picked(string path)

    onCurrentChanged: if (current !== "") files = [current].concat(files.filter(f => f !== current))
    readonly property Connections projects: Connections {
        target: Workspace
        function onOpened() { switcher.files = [] }
    }

    // Opens it (going down from the current file, or up from the last), or steps when open.
    function step(direction) {
        if (!opened) {
            // The current file first (also after reopening the project on it), and not those
            // since deleted.
            files = [current].concat(files.filter(f => f !== current && Workspace.files.indexOf(f) >= 0))
            if (files.length < 2)
                return
            chosen = direction > 0 ? 1 : files.length - 1
            placeBy(cursorRect())
            open()
            return
        }
        chosen = (chosen + direction + files.length) % files.length
    }
    function pick() {
        const path = files[chosen]
        close()
        if (path !== undefined && chosen !== 0)
            picked(path)
    }

    // Under the cursor, or above it when there is no room below; in the middle without one.
    function placeBy(rect) {
        const margin = 8
        const room = parent.height - margin
        if (!rect || rect.y < 0 || rect.y > parent.height) {
            x = Math.round((parent.width - width) / 2)
            y = Math.round(parent.height / 5)
            return
        }
        x = Math.round(Math.max(margin, Math.min(rect.x - 12, parent.width - width - margin)))
        const below = rect.y + rect.height + 4
        y = Math.round(below + height <= room ? below : Math.max(margin, rect.y - height - 4))
    }

    parent: T.Overlay.overlay
    width: 360
    height: Math.min(list.contentHeight + 12, 420)
    padding: 6
    modal: false
    focus: true
    closePolicy: T.Popup.CloseOnPressOutside
    background: Rectangle {
        color: Theme.surface
        radius: Theme.menuRadius
        border.width: 1
        border.color: Theme.borderStrong
    }

    contentItem: ListView {
        id: list
        focus: true
        clip: true
        model: switcher.files
        currentIndex: switcher.chosen
        highlightMoveDuration: 0
        Keys.onReleased: event => {
            if (event.key === Qt.Key_Control) {
                event.accepted = true
                switcher.pick()
            }
        }
        Keys.onEscapePressed: switcher.close()
        delegate: Rectangle {
            id: row
            required property string modelData
            required property int index
            readonly property int slash: modelData.lastIndexOf("/")
            width: ListView.view.width
            height: 30
            radius: Theme.rowRadius
            color: index === switcher.chosen ? Theme.neutral : "transparent"
            Row {
                anchors.verticalCenter: parent.verticalCenter
                x: 8
                spacing: 8
                Icon { name: "fileText"; size: 15; color: Theme.muted; anchors.verticalCenter: parent.verticalCenter }
                UiText {
                    text: row.modelData.slice(row.slash + 1)
                    font.weight: row.index === switcher.chosen ? Font.Medium : Font.Normal
                    anchors.verticalCenter: parent.verticalCenter
                }
                UiText {
                    visible: row.slash > 0
                    text: row.modelData.slice(0, row.slash)
                    color: Theme.faint
                    font.pixelSize: Theme.small
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            TapHandler {
                onTapped: {
                    switcher.chosen = row.index
                    switcher.pick()
                }
            }
        }
    }
}
