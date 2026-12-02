import QtQuick
import QtQuick.Controls
import PeerType

// Over the pages while the document has an error and they are the last compile's without one
// (not the text as it is): a small "Not up to date", so that they are not taken for the text now.
Badge {
    objectName: "staleBadge"
    // The workspace's state, as the status strip reads it ("Pages from the last compile without
    // errors"); a past commit shown has its own banner.
    property int errors: Workspace.errorCount
    property bool shownAsCode: Workspace.errorsShownAsCode
    property bool pastCommit: Workspace.previewing !== ""
    visible: errors > 0 && !shownAsCode && !pastCommit
    tone: "warning"
    iconName: "alertTriangle"
    text: "Not up to date"
    HoverHandler { id: hover }
    ToolTip.visible: hover.hovered
    ToolTip.delay: 300
    ToolTip.text: "The pages are from the last compile without errors: fix the error to update them"
}
