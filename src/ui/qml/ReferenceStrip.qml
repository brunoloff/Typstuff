import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Typstuff
import "NavHelp.js" as NavHelp

// On a label (`<name>`) or a reference to one (`@name`) in the source: every place in the
// project that has it, the label first, under the cursor's line; F8 and Shift+F8 (or a click)
// go to the next or previous one.
T.Popup {
    id: strip
    required property var area
    required property var source
    required property bool active
    property bool completionsOpen: false
    property string label: ""
    property var places: []    // Workspace.labelReferences(label)
    property int current: -1   // the place the cursor is on, if it is one of them
    signal chosen(string path, int position)

    function refresh() {
        const language = source.language.id
        const name = area.selectionStart === area.selectionEnd ? NavHelp.labelAt(area.text, area.cursorPosition, language) : ""
        if (name === "" || !active || completionsOpen) {
            label = ""
            close()
            return
        }
        if (name !== label) {
            label = name
            places = Workspace.labelReferences(name)
        }
        const token = NavHelp.tokenAt(area.text, area.cursorPosition, language)
        current = places.findIndex(p => p.path === source.path && p.position === token.start)
        if (places.length > 0)
            open()
        else
            close()
    }
    // F8 (1) and Shift+F8 (-1): the next or previous place, round the end.
    function step(direction) {
        if (!opened || places.length === 0)
            return false
        const from = current >= 0 ? current : (direction > 0 ? -1 : 0)
        const next = (from + direction + places.length) % places.length
        current = next // before the jump lands, for a quick next F8
        chosen(places[next].path, places[next].position)
        return true
    }
    onActiveChanged: refreshLater.restart()
    onCompletionsOpenChanged: refreshLater.restart()

    readonly property Timer refreshLater: Timer { interval: 150; onTriggered: strip.refresh() }
    readonly property Connections follow: Connections {
        target: strip.area
        function onCursorPositionChanged() { strip.refreshLater.restart() }
        function onTextChanged() { strip.label = ""; strip.refreshLater.restart() } // counted again
    }

    x: Math.max(0, Math.min(area.cursorRectangle.x - 12, area.width - width - 8))
    y: area.cursorRectangle.y + area.cursorRectangle.height + 4
    width: 460
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
    padding: 8
    focus: false
    closePolicy: T.Popup.NoAutoClose
    background: Rectangle {
        color: Theme.surface
        radius: Theme.menuRadius
        border.width: 1
        border.color: Theme.borderStrong
    }

    contentItem: ColumnLayout {
        spacing: 2
        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: 4
            UiText {
                Layout.fillWidth: true
                readonly property int count: strip.places.filter(p => !p.definition).length
                text: (count === 1 ? "1 reference" : count + " references") + " to " + strip.label
                color: Theme.muted
                font.pixelSize: Theme.small
            }
            UiText { text: "F8 next · Shift+F8 previous"; color: Theme.faint; font.pixelSize: Theme.small }
        }
        Repeater {
            model: strip.places.slice(0, 12)
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                Layout.fillWidth: true
                implicitHeight: 24
                radius: Theme.rowRadius
                color: index === strip.current ? Theme.neutral : hover.hovered ? Theme.hover : "transparent"
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 8
                    UiText {
                        text: row.modelData.path.slice(row.modelData.path.lastIndexOf("/") + 1) + ":" + row.modelData.line
                        font.pixelSize: Theme.small
                        font.weight: row.modelData.definition ? Font.Medium : Font.Normal
                    }
                    UiText {
                        Layout.fillWidth: true
                        text: row.modelData.context
                        color: Theme.muted
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.small - 1
                        elide: Text.ElideRight
                    }
                }
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: strip.chosen(row.modelData.path, row.modelData.position) }
            }
        }
        UiText {
            visible: strip.places.length > 12
            text: "and " + (strip.places.length - 12) + " more (F8 goes through all)"
            color: Theme.faint
            font.pixelSize: Theme.small
        }
    }
}
