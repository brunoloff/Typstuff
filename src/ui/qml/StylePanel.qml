pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff
import "StyleScopes.js" as StyleScopes

// The document's style: the set rules of the file being edited (#set text(...), #set
// heading(...)), grouped by where they apply (the whole document, a block, a show rule's
// elements), each with the call inspector's property editors and a note when a later rule of the
// same kind sets the same again; new rules added after the last one (or at the top of the file).
Item {
    id: panel
    required property var editor // EditorPane
    property var rules: []
    readonly property var groups: StyleScopes.grouped(editor.textRange(0, editor.length), rules, p => editor.lineOf(p))
    readonly property var kinds: ["text", "par", "page", "heading", "figure", "table", "list", "enum",
                                  "block", "math.equation", "link", "footnote.entry", "outline", "bibliography"]

    // For the property editors: the source and edits to it.
    function textOf(range) { return editor.textRange(range.start, range.end) }
    function applyEdit(edit) {
        editor.replaceRange(edit.from, edit.to, edit.text)
        refresh()
    }
    function done() {}
    property string deckHint: "" // in a slide deck, where its body text's size is set
    function refresh() {
        rules = visible ? editor.source.setRules() : []
        deckHint = visible ? StyleScopes.deckSizeHint(editor.textRange(0, 4000)) : ""
    }

    // A new rule goes after the last one, else after the imports at the top.
    function addRule(name) {
        let at = 0
        if (rules.length > 0)
            at = rules[rules.length - 1].range.end
        else {
            const head = editor.textRange(0, 4000)
            const imports = /^(?:\s*#import[^\n]*\n)*/.exec(head)[0]
            at = imports.length
        }
        const before = at > 0 && editor.textRange(at - 1, at) !== "\n" ? "\n" : ""
        editor.replaceRange(at, at, before + "#set " + name + "()" + (at === 0 ? "\n" : ""))
        refresh()
    }

    onVisibleChanged: refresh()
    Connections {
        target: panel.editor
        function onContentChanged() { if (panel.visible) refreshTimer.restart() }
        function onPathChanged() { panel.refresh() }
    }
    Timer { id: refreshTimer; interval: 250; onTriggered: panel.refresh() }

    // A LaTeX file's style is its preamble's settings (LatexStyle), not Typst's set rules.
    readonly property bool latex: editor.language.id === "latex"
    LatexStyle {
        anchors.fill: parent
        anchors.margins: 10
        visible: panel.visible && panel.latex
        editor: panel.editor
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8
        visible: !panel.latex
        UiText { text: "Document style"; font.weight: Font.Medium }
        UiText {
            Layout.fillWidth: true
            text: panel.rules.length === 0 ? "No set rules in " + panel.editor.path + " yet." : "Set rules in " + panel.editor.path
            color: Theme.muted
            font.pixelSize: Theme.small
            wrapMode: Text.Wrap
        }
        UiText {
            objectName: "deckSizeHint"
            visible: text !== ""
            Layout.fillWidth: true
            text: panel.deckHint
            color: Theme.accentText
            font.pixelSize: Theme.small
            wrapMode: Text.Wrap
        }
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            ColumnLayout {
                width: parent.width
                spacing: 8
                Repeater {
                    model: panel.groups
                    delegate: ColumnLayout {
                        id: group
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 6
                        UiText {
                            objectName: "styleScope"
                            Layout.fillWidth: true
                            text: group.modelData.label
                            color: Theme.muted
                            font.pixelSize: Theme.small
                            font.weight: Font.Medium
                            wrapMode: Text.Wrap
                        }
                        Repeater {
                            model: group.modelData.entries
                            delegate: StyleRuleCard { panel: panel }
                        }
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Icon { name: "plus"; size: 13; color: Theme.faint }
            PComboBox {
                Layout.fillWidth: true
                displayText: "Add a rule for…"
                model: panel.kinds
                onActivated: index => panel.addRule(panel.kinds[index])
            }
        }
    }
}
