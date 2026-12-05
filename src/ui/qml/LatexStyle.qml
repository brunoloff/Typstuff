pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff

// The document style of a LaTeX file (StylePanel shows it for one): its preamble's settings,
// LaTeX's counterpart of Typst's set rules — the class's options, geometry's, hyperref's setup,
// the lengths set with \setlength, the font packages — each value edited where it is written;
// an option added to a group's list. It reads and writes the preamble only.
ColumnLayout {
    id: style
    required property var editor // EditorPane
    property var groups: []
    readonly property var titles: ({ class: "Class options", geometry: "Page (geometry)",
                                     hyperref: "Links (hyperref)", length: "Lengths", font: "Font packages" })

    function refresh() { groups = visible ? editor.source.preambleSettings() : [] }
    // A key's or value's text written over where it is.
    function write(part, text) {
        if (text === part.text)
            return
        editor.replaceRange(part.start, part.end, text)
        refresh()
    }
    // An option ("12pt", "margin=2cm") added at the end of a group's list.
    function add(group, text) {
        const t = text.trim()
        if (!group.list || t === "")
            return
        const at = group.list.end
        editor.replaceRange(at, at, (group.list.text.trim() === "" ? "" : ",") + t)
        refresh()
    }

    onVisibleChanged: refresh()
    Connections {
        target: style.editor
        function onContentChanged() { if (style.visible) refreshTimer.restart() }
        function onPathChanged() { style.refresh() }
    }
    Timer { id: refreshTimer; interval: 250; onTriggered: style.refresh() }

    spacing: 8
    UiText { text: "Document style"; font.weight: Font.Medium }
    UiText {
        objectName: "latexStyleNote"
        Layout.fillWidth: true
        text: style.groups.length === 0 ? "No settings in " + style.editor.path + "'s preamble."
                                        : "The preamble of " + style.editor.path
        color: Theme.muted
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
            spacing: 10
            Repeater {
                model: style.groups
                delegate: ColumnLayout {
                    id: group
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 4
                    UiText {
                        objectName: "latexStyleGroup"
                        text: style.titles[group.modelData.group] ?? group.modelData.group
                        color: Theme.muted
                        font.pixelSize: Theme.small
                        font.weight: Font.Medium
                    }
                    Repeater {
                        model: group.modelData.items
                        delegate: RowLayout {
                            id: row
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 6
                            // A flag ("a4paper") is its key alone, edited as it is.
                            UiText {
                                visible: row.modelData.value !== null
                                text: row.modelData.key.text
                                font.pixelSize: Theme.small
                                Layout.preferredWidth: 96
                                elide: Text.ElideRight
                            }
                            PTextField {
                                objectName: "latexSetting:" + row.modelData.key.text
                                Layout.fillWidth: true
                                implicitHeight: 26
                                mono: true
                                readonly property var part: row.modelData.value ?? row.modelData.key
                                text: part.text
                                onAccepted: style.write(part, text)
                            }
                        }
                    }
                    PTextField {
                        objectName: "latexAdd:" + group.modelData.group
                        visible: group.modelData.list !== null
                        Layout.fillWidth: true
                        implicitHeight: 26
                        mono: true
                        placeholderText: "Add an option (key=value)…"
                        onAccepted: { style.add(group.modelData, text); text = "" }
                    }
                }
            }
        }
    }
}
