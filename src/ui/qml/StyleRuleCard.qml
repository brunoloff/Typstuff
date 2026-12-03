import QtQuick
import QtQuick.Layouts
import Typstuff
import "StyleScopes.js" as StyleScopes

// One set rule in the Style panel: the call inspector's property editors, faded with a note when
// a later rule of the same kind, where this one applies, sets the same again. A double click
// goes to it in the source.
Rectangle {
    id: card
    required property var modelData // StyleScopes.grouped's entry: {rule, line, replaced, by, overridden}
    required property var panel     // StylePanel: the inspector's host
    readonly property string note: StyleScopes.note(modelData)
    objectName: "styleRule"
    Layout.fillWidth: true
    implicitHeight: column.implicitHeight + 16
    radius: Theme.radius
    color: Theme.surface
    border.width: 1
    border.color: Theme.border
    ColumnLayout {
        id: column
        x: 8
        y: 8
        width: parent.width - 16
        spacing: 4
        CallInspector {
            Layout.fillWidth: true
            opacity: card.modelData.overridden ? 0.55 : 1
            host: card.panel
            call: card.modelData.rule
            expanded: true
            foldable: false
        }
        UiText {
            objectName: "overriddenNote"
            visible: card.note !== ""
            Layout.fillWidth: true
            text: card.note
            color: Theme.warningText
            font.pixelSize: Theme.small
            wrapMode: Text.Wrap
        }
    }
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onDoubleTapped: card.panel.editor.setCursor(card.modelData.rule.range.start)
    }
}
