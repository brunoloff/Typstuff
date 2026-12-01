import QtQuick
import QtQuick.Layouts
import PeerType

// Under the editor: errors (click for the list), compile time, whether typing goes through the
// pages, and the cursor's place.
Rectangle {
    id: strip
    property var position: ({ line: 1, column: 1 })
    property bool pagesActive: false // typing goes through the pages (Enter starts a paragraph)
    signal problemsRequested()
    implicitHeight: 28
    color: Theme.surface
    Hairline { width: parent.width }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 14
        Row {
            spacing: 5
            Icon {
                name: Workspace.errorCount > 0 ? "alertCircle" : "circleCheck"
                size: 14
                color: Workspace.errorCount > 0 ? Theme.dangerText : Theme.successText
                anchors.verticalCenter: parent.verticalCenter
            }
            UiText {
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Theme.small
                color: Workspace.errorCount > 0 ? Theme.dangerText : Theme.successText
                text: Workspace.errorCount === 0 ? (Workspace.diagnostics.length > 0
                        ? Workspace.diagnostics.length + (Workspace.diagnostics.length === 1 ? " warning" : " warnings") : "No errors")
                      : Workspace.errorCount + (Workspace.errorCount === 1 ? " error" : " errors")
            }
            HoverHandler { cursorShape: Workspace.diagnostics.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor }
            TapHandler { enabled: Workspace.diagnostics.length > 0; onTapped: strip.problemsRequested() }
        }
        UiText {
            // It gives way (cut short) before the cursor's place does.
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            elide: Text.ElideRight // never drawn over what follows
            font.pixelSize: Theme.small
            color: Theme.muted
            objectName: "compileTime"
            // After a failed compile the pages are the last good ones: no "Compiled in" then.
            text: Workspace.errorsShownAsCode ? "Errors shown as code on the pages"
                : Workspace.errorCount > 0 ? "Pages from the last compile without errors"
                : Workspace.compileMs > 0 ? "Compiled in " + Workspace.compileMs + " ms" : Workspace.compileStatus
        }
        UiText {
            objectName: "typingOnPages"
            visible: strip.pagesActive
            // Second to give way, after the compile time; Ln and Col stay whole.
            Layout.minimumWidth: 0
            Layout.maximumWidth: implicitWidth
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: "Typing on the pages (Ctrl+Enter: source)"
            font.pixelSize: Theme.small
            color: Theme.accentText
        }
        UiText { objectName: "cursorPlace"; font.pixelSize: Theme.small; color: Theme.muted; text: "Ln " + strip.position.line + ", Col " + strip.position.column }
    }
}
