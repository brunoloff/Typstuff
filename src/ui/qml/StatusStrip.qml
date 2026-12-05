import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff
import "ErrorHelp.js" as ErrorHelp
import "ErrorSteps.js" as ErrorSteps

// Under the editor: errors (click for the list), the first error's message (click to go to it),
// compile time, whether typing goes through the pages, and the cursor's place.
Rectangle {
    id: strip
    property var position: ({ line: 1, column: 1 })
    property bool pagesActive: false // typing goes through the pages (Enter starts a paragraph)
    signal problemsRequested()
    // TeX's box warnings not listed (Settings → LaTeX), and whether the list has anything to show.
    readonly property int boxesHidden: Workspace.settings.boxWarnings ? 0 : Workspace.boxWarningCount
    readonly property bool listed: Workspace.diagnostics.length > 0 || Workspace.boxWarningCount > 0
    signal errorChosen(string path, int position)
    readonly property var firstError: ErrorSteps.first(Workspace.diagnostics)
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
                        ? Workspace.diagnostics.length + (Workspace.diagnostics.length === 1 ? " warning" : " warnings")
                        : "No errors" + (strip.boxesHidden > 0 ? " (" + strip.boxesHidden + " box warnings hidden)" : ""))
                      : Workspace.errorCount + (Workspace.errorCount === 1 ? " error" : " errors")
            }
            HoverHandler { cursorShape: strip.listed ? Qt.PointingHandCursor : Qt.ArrowCursor }
            TapHandler { enabled: strip.listed; onTapped: strip.problemsRequested() }
        }
        UiText {
            objectName: "firstError"
            visible: strip.firstError !== null
            // The first to give way, cut short to fit.
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.maximumWidth: implicitWidth
            elide: Text.ElideRight
            font.pixelSize: Theme.small
            color: strip.firstError && strip.firstError.error ? Theme.dangerText : Theme.warningText
            // One in a package's file (no call of the project to show it at) says which package,
            // and a click lists the problems: the package's file is not opened.
            readonly property bool inPackage: strip.firstError !== null && ErrorSteps.inPackage(strip.firstError.path)
            text: !strip.firstError ? ""
                  : ErrorHelp.message(strip.firstError) + (inPackage ? " (in " + strip.firstError.path + ")"
                                                                     : " (" + strip.firstError.path + ":" + strip.firstError.line + ")")
            HoverHandler { id: firstHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: parent.inPackage ? strip.problemsRequested() : strip.errorChosen(strip.firstError.path, strip.firstError.start) }
            ToolTip.visible: firstHover.hovered
            ToolTip.delay: 500
            ToolTip.text: "Go to it (F8: the next error, Shift+F8: the one before)"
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
            text: Workspace.compileNote !== "" ? Workspace.compileNote
                : Workspace.errorsShownAsCode ? "Errors shown as code on the pages"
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
