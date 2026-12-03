import QtQuick
import Typstuff

// One match in the search panel: its line number and the line around it, the match in bold,
// and "×2" when it stands for more on its line. While replacing, a box to leave it out and the
// match struck through, an arrow, then its replacement.
Rectangle {
    id: row
    objectName: "searchHitRow"
    required property var hit // {path, position, line, preview, matchStart, matchLength}
    property bool current: false
    property bool replacing: false
    property string replacement: ""
    property bool matchCase: false // else the replacement takes the match's case
    property bool ticked: true
    signal chosen()
    signal tickToggled()

    height: 26
    radius: 5
    color: current ? Theme.neutral : hover.hovered ? Theme.hover : "transparent"

    function escaped(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }
    readonly property string p: hit.preview
    readonly property int a: hit.matchStart
    readonly property int b: hit.matchStart + hit.matchLength
    readonly property string matched: p.substring(a, b)
    readonly property string replacedBy: matchCase ? replacement : Workspace.caseLike(matched, replacement)
    readonly property string match: replacing
        ? "<s>" + escaped(matched) + "</s> → <b>" + escaped(replacedBy) + "</b>"
        : "<b>" + escaped(matched) + "</b>"

    PCheckBox {
        id: tick
        objectName: "searchTick"
        visible: row.replacing
        x: 4
        width: 18
        anchors.verticalCenter: parent.verticalCenter
        checked: row.ticked
        focusPolicy: Qt.NoFocus
        onToggled: row.tickToggled()
    }
    UiText {
        id: lineNumber
        x: row.replacing ? 24 : 6
        width: 24
        anchors.verticalCenter: parent.verticalCenter
        font.family: Theme.monoFont
        font.pixelSize: Theme.small
        color: Theme.faint
        text: row.hit.line
    }
    UiText {
        id: more
        objectName: "searchHitMore"
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        visible: (row.hit.onLine ?? 1) > 1
        text: "×" + row.hit.onLine
        font.pixelSize: Theme.small
        color: Theme.faint
    }
    UiText {
        anchors.left: lineNumber.right
        anchors.right: more.visible ? more.left : parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        font.family: Theme.monoFont
        font.pixelSize: Theme.small
        textFormat: Text.StyledText
        opacity: row.replacing && !row.ticked ? 0.45 : 1
        text: row.escaped(row.p.substring(0, row.a)) + row.match + row.escaped(row.p.substring(row.b))
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: row.chosen() }
}
