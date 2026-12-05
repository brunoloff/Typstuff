pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Typstuff

// An edit the assistant proposed (docs/ai.md, "The conversation"): its file and line, the text
// before and after, and while it waits for an answer, Accept and Reject.
ColumnLayout {
    id: card
    property string path
    property int line
    property string oldText
    property string newText
    property bool pending: false
    property bool placeable: true // its file and line a link to the place
    signal placeChosen()
    signal accepted()
    signal rejected()
    spacing: 4

    component Excerpt: Rectangle {
        id: excerpt
        property alias text: body.text
        property bool removed: false
        Layout.fillWidth: true
        implicitHeight: body.implicitHeight + 8
        radius: Theme.rowRadius
        color: removed ? Theme.dangerBg : Theme.successBg
        UiText {
            id: body
            anchors.fill: parent
            anchors.margins: 4
            font.family: Theme.monoFont
            font.pixelSize: Theme.small
            font.strikeout: excerpt.removed
            color: excerpt.removed ? Theme.dangerText : Theme.successText
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 8
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Icon { name: "arrowsDiff"; size: 14; color: Theme.muted }
        UiText {
            Layout.fillWidth: true
            text: "Edit · " + card.path + ":" + card.line
            color: Theme.muted
            font.pixelSize: Theme.small
            TapHandler { enabled: card.placeable; onTapped: card.placeChosen() }
            HoverHandler { enabled: card.placeable; cursorShape: Qt.PointingHandCursor }
        }
    }
    Excerpt { text: card.oldText; removed: true }
    Excerpt { text: card.newText; visible: card.newText !== "" }
    RowLayout {
        visible: card.pending
        spacing: 6
        PButton { objectName: "aiEditAccept"; iconName: "check"; text: "Accept"; onClicked: card.accepted() }
        PButton { objectName: "aiEditReject"; iconName: "x"; text: "Reject"; onClicked: card.rejected() }
    }
}
