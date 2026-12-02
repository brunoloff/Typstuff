import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import PeerType
import "InsertTexts.js" as InsertTexts
import "SlideEdits.js" as SlideEdits

// Ctrl+K: headings, labels (each with what it marks: "Table 3: Spectral gaps"), files, what
// can be inserted and commands (those on slides too), found by typing.
T.Popup {
    id: commandPalette
    signal fileChosen(string path, int position)
    signal command(string action)
    // The last entry for any text typed: that text searched for in the project.
    signal searchWanted(string text)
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

    readonly property var commands: [
        { text: "Save and push", icon: "cloudUpload", action: "push", keys: "Ctrl+S" },
        { text: "Share…", icon: "share", action: "share" },
        { text: "Show history", icon: "history", action: "history", keys: "Ctrl+Shift+H" },
        { text: "Show history of this file", icon: "history", action: "historyFile" },
        { text: "Next layout: side by side, one side at a time, separate windows", icon: "files", action: "next-layout", keys: "Ctrl+\\" },
        { text: "Switch sides: type on the pages or in the source", icon: "currentLocation", action: "reveal", keys: "Ctrl+Enter" },
        { text: "Bullet list", icon: "list", action: "format-bullet", keys: "Ctrl+Shift+8" },
        { text: "Numbered list", icon: "listNumbers", action: "format-numbered", keys: "Ctrl+Shift+7" },
        { text: "Heading 1", icon: "h1", action: "format-heading1", keys: "Ctrl+Alt+1" },
        { text: "Heading 2", icon: "h2", action: "format-heading2", keys: "Ctrl+Alt+2" },
        { text: "Heading 3", icon: "h3", action: "format-heading3", keys: "Ctrl+Alt+3" },
        { text: "Body text (no heading or list)", icon: "pilcrow", action: "format-paragraph", keys: "Ctrl+Alt+0" },
        { text: "Single page: the pages one at a time (slides)", icon: "file", action: "single-page" },
        { text: "Continuous pages", icon: "files", action: "continuous-pages" },
        { text: "Zoom in", icon: "zoomIn", action: "zoom-in", keys: "Ctrl++" },
        { text: "Zoom out", icon: "zoomOut", action: "zoom-out", keys: "Ctrl+-" },
        { text: "Zoom: actual size", icon: "zoomReset", action: "zoom-reset", keys: "Ctrl+0" },
        { text: "Layout: source and pages side by side", icon: "files", action: "layout-split" },
        { text: "Layout: one side at a time", icon: "files", action: "layout-one" },
        { text: "Layout: pages in a separate window", icon: "files", action: "layout-windows" },
        { text: "Dock: the step around this one", icon: "chevronUp", action: "dock-out", keys: "Alt+Shift+Up" },
        { text: "Dock: the step inside this one", icon: "chevronDown", action: "dock-in", keys: "Alt+Shift+Down" },
        { text: "Toggle author colours in margin", icon: "palette", action: "margin" },
        { text: "Find in the file", icon: "search", action: "find", keys: "Ctrl+F" },
        { text: "Replace in the file", icon: "pencil", action: "replace", keys: "Ctrl+H" },
        { text: "Search the project", icon: "search", action: "search", keys: "Ctrl+Shift+F" },
        { text: "Export PDF…", icon: "fileTypePdf", action: "pdf", keys: "Ctrl+E" },
        { text: "New file", icon: "filePlus", action: "new" },
        { text: "Open project…", icon: "folderOpen", action: "open", keys: "Ctrl+O" },
        { text: "Settings", icon: "settings", action: "settings", keys: "Ctrl+," }
    ]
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
        const out = []
        for (const e of Workspace.outline) {
            const note = e.kind === "label" ? labelNotes[e.text] ?? "" : ""
            if (e.kind !== "figure" && (matches(e.text) || note !== "" && matches(note)) && q !== "")
                out.push({ group: e.kind === "heading" ? "Headings" : "Labels", text: e.kind === "label" ? "<" + e.text + ">" : e.text,
                           note: note, icon: e.kind === "heading" ? "hash" : "tag", detail: e.path + ":" + e.line, path: e.path, position: e.position })
        }
        for (const f of Workspace.files)
            if (matches(f) && q !== "")
                out.push({ group: "Files", text: f, icon: "fileText", detail: "", path: f, position: 0 })
        for (const c of InsertTexts.items)
            if (matches(c.text) || matches("Insert " + c.text))
                out.push({ group: "Insert", text: c.text, icon: c.icon, detail: "", action: c.action })
        for (const c of commands.concat(SlideEdits.commands))
            if (matches(c.text))
                out.push({ group: "Commands", text: c.text, icon: c.icon, detail: c.keys ?? "", action: c.action })
        results = out.slice(0, 59).concat(q === "" ? [] : [{ group: "Search", text: "Search the project for “" + query.text.trim() + "”",
                                                             icon: "search", detail: "Ctrl+Shift+F", search: query.text.trim() }])
        current = 0
    }
    function choose(item) {
        close()
        if (item.search)
            searchWanted(item.search)
        else if (item.action)
            command(item.action)
        else
            fileChosen(item.path, item.position)
    }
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
                    Icon { name: row.modelData.icon; size: 15; color: Theme.muted }
                    UiText { text: row.modelData.text; Layout.fillWidth: !row.modelData.note }
                    UiText {
                        visible: !!row.modelData.note
                        text: row.modelData.note ?? ""
                        color: Theme.muted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    UiText { text: row.modelData.detail; color: Theme.faint; font.pixelSize: Theme.small }
                }
                HoverHandler { onHoveredChanged: if (hovered) commandPalette.current = row.index }
                TapHandler { onTapped: commandPalette.choose(row.modelData) }
            }
        }
    }
}
