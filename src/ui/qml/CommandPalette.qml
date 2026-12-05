import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Typstuff
import "InsertTexts.js" as InsertTexts
import "SlideEdits.js" as SlideEdits
import "SlideText.js" as SlideText
import "PaletteCommands.js" as PaletteCommands

// Ctrl+K: headings, labels (each with what it marks: "Table 3: Spectral gaps"), files, what
// can be inserted and commands (in a deck, those on slides too, greyed while the cursor is not
// in a slide), found by typing; what can be inserted first when the query names it ("proof",
// "equation").
T.Popup {
    id: commandPalette
    signal fileChosen(string path, int position)
    signal command(string action)
    // The last entry for any text typed: that text searched for in the project.
    signal searchWanted(string text)
    required property var editor // EditorPane: whether its cursor is in a slide
    // Whether the cursor was in a slide as the palette opened: the commands on the slide at the
    // cursor do nothing elsewhere.
    property bool inSlide: false
    function onSlideCommand(action) { return action.startsWith("slide-") && SlideEdits.commands.some(c => c.action === action && !c.keys) }
    parent: T.Overlay.overlay
    x: (parent.width - width) / 2
    y: 80
    width: 520
    padding: 0
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
    modal: true
    focus: true
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside
    T.Overlay.modal: Rectangle { color: "#14000000" }
    background: Card { border.color: Theme.borderStrong }

    readonly property var commands: PaletteCommands.commands
    property var results: []
    property int current: 0
    // What each label marks, from the latest compile ({name: "Table 3: Spectral gaps"}); asked
    // for each time the palette opens.
    property var labelNotes: ({})
    Connections {
        target: Workspace
        function onLabelsReady(labels) {
            const notes = {}
            for (const l of labels)
                notes[l.name] = [l.reading, l.text].filter(t => t).join(": ")
            commandPalette.labelNotes = notes
            if (commandPalette.opened)
                commandPalette.refresh()
        }
    }

    function refresh() {
        const q = query.text.trim().toLowerCase()
        const matches = s => q === "" || s.toLowerCase().indexOf(q) >= 0
        const places = []
        const latex = Workspace.language.id === "latex"
        for (const e of Workspace.outline) {
            const note = e.kind === "label" ? labelNotes[e.text] ?? "" : ""
            const label = latex ? "\\label{" + e.text + "}" : "<" + e.text + ">"
            if (e.kind !== "figure" && (matches(e.text) || note !== "" && matches(note)) && q !== "")
                places.push({ group: e.kind === "heading" ? "Headings" : "Labels", text: e.kind === "label" ? label : e.text,
                              note: note, icon: e.kind === "heading" ? "hash" : "tag", detail: e.path + ":" + e.line, path: e.path, position: e.position })
        }
        for (const f of Workspace.files)
            if (matches(f) && q !== "")
                places.push({ group: "Files", text: f, icon: "fileText", detail: "", path: f, position: 0 })
        // A deck's inserts and slide commands only in a deck (as the Insert menu has them).
        const deck = Workspace.outline.some(e => e.slide)
        const inserts = InsertTexts.ordered(deck, Workspace.language.id).filter(c => !c.separator && (matches(c.text) || matches("Insert " + c.text)))
                                   .map(c => ({ group: "Insert", text: c.text, icon: c.icon, detail: "", action: c.action }))
        const actions = commands.concat(deck && !latex ? SlideEdits.commands : []).filter(c => matches(c.text))
                                .map(c => ({ group: "Commands", text: c.text, icon: c.icon, detail: c.keys ?? "", action: c.action,
                                             disabled: !inSlide && onSlideCommand(c.action) }))
        const out = PaletteCommands.ranked(q, places, inserts, actions)
        results = out.slice(0, 59).concat(q === "" ? [] : [{ group: "Search", text: "Search the project for “" + query.text.trim() + "”",
                                                             icon: "search", detail: "Ctrl+Shift+F", search: query.text.trim() }])
        current = 0
    }
    function choose(item) {
        if (item.disabled)
            return
        close()
        if (item.search)
            searchWanted(item.search)
        else if (item.action)
            command(item.action)
        else
            fileChosen(item.path, item.position)
    }
    onAboutToShow: inSlide = SlideText.slideAt(SlideText.slides(editor.textRange(0, editor.length)), editor.cursorPosition) >= 0
    onOpened: { query.text = ""; refresh(); query.forceActiveFocus(); Workspace.requestLabels() }

    contentItem: ColumnLayout {
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 12
            spacing: 8
            Icon { name: "search"; size: 16; color: Theme.faint }
            T.TextField {
                id: query
                Layout.fillWidth: true
                implicitHeight: 24
                verticalAlignment: TextInput.AlignVCenter
                selectionColor: Theme.accentBg
                selectedTextColor: Theme.ink
                font.family: Theme.sansFont
                font.pixelSize: 14
                color: Theme.ink
                placeholderText: "Go to a heading, label, file or command, or search the project"
                placeholderTextColor: Theme.faint
                background: null
                onTextChanged: commandPalette.refresh()
                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: query.text === ""
                    text: query.placeholderText
                    color: Theme.faint
                    font: query.font
                }
                Keys.onDownPressed: commandPalette.current = Math.min(commandPalette.results.length - 1, commandPalette.current + 1)
                Keys.onUpPressed: commandPalette.current = Math.max(0, commandPalette.current - 1)
                Keys.onReturnPressed: if (commandPalette.results.length > 0) commandPalette.choose(commandPalette.results[commandPalette.current])
            }
            UiText { text: "Ctrl+K"; font.pixelSize: Theme.caption; color: Theme.faint }
        }
        Hairline { Layout.fillWidth: true }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 360)
            Layout.margins: 6
            clip: true
            model: commandPalette.results
            currentIndex: commandPalette.current
            section.property: "group"
            section.delegate: UiText {
                required property string section
                text: section
                font.pixelSize: Theme.caption
                color: Theme.faint
                leftPadding: 8
                topPadding: 6
                bottomPadding: 3
            }
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width
                height: 30
                radius: Theme.rowRadius
                color: index === commandPalette.current ? Theme.neutral : "transparent"
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8
                    Icon { name: row.modelData.icon; size: 15; color: row.modelData.disabled ? Theme.faint : Theme.muted }
                    UiText { text: row.modelData.text; Layout.fillWidth: !row.modelData.note; color: row.modelData.disabled ? Theme.faint : Theme.ink }
                    UiText {
                        visible: !!row.modelData.note
                        text: row.modelData.note ?? ""
                        color: Theme.muted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    UiText { text: row.modelData.disabled ? "the cursor is not in a slide" : row.modelData.detail; color: Theme.faint; font.pixelSize: Theme.small }
                }
                HoverHandler { onHoveredChanged: if (hovered) commandPalette.current = row.index }
                TapHandler { onTapped: commandPalette.choose(row.modelData) }
            }
        }
    }
}
