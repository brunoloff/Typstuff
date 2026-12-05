import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Typstuff

// Settings: sections in a sidebar, each a page of labelled fields. Changes save as they are
// made.
T.Popup {
    id: dialog
    objectName: "settingsDialog"
    property string page: "collaboration"
    readonly property var s: Workspace.settings
    function openPage(name) { page = name; open() }

    parent: T.Overlay.overlay
    anchors.centerIn: parent
    width: 720
    // At least 470, taller when a page needs it (wrapped rows), never past the window.
    height: Math.min(parent ? parent.height - 40 : 470, Math.max(470, implicitContentHeight))
    clip: true
    modal: true
    focus: true
    padding: 0
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside
    T.Overlay.modal: Rectangle { color: Theme.dim }
    background: Card { clip: true }

    component Section: Rectangle {
        id: section
        property string name
        property string label
        property string iconName
        Layout.fillWidth: true
        implicitHeight: 30
        radius: Theme.rowRadius
        color: dialog.page === name ? Theme.neutral : hover.hovered ? Theme.hover : "transparent"
        Row {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Icon { name: section.iconName; size: 15; color: dialog.page === section.name ? Theme.ink : Theme.muted; anchors.verticalCenter: parent.verticalCenter }
            UiText { text: section.label; color: dialog.page === section.name ? Theme.ink : Theme.muted; anchors.verticalCenter: parent.verticalCenter }
        }
        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: dialog.page = section.name }
    }
    component Field: UiText {
        color: Theme.muted
        Layout.preferredWidth: 150
        Layout.alignment: Qt.AlignTop | Qt.AlignLeft
        Layout.topMargin: 7
    }
    component Note: Rectangle {
        id: note
        property alias text: noteText.text
        Layout.fillWidth: true
        Layout.columnSpan: 2
        Layout.topMargin: 10
        implicitHeight: noteText.implicitHeight + 20
        radius: Theme.radius
        color: Theme.neutral
        Row {
            x: 12
            y: 10
            spacing: 6
            Icon { name: "infoCircle"; size: 14; color: Theme.muted }
            UiText { id: noteText; width: note.width - 44; wrapMode: Text.Wrap; elide: Text.ElideNone; font.pixelSize: Theme.small; color: Theme.muted }
        }
    }

    contentItem: RowLayout {
        spacing: 0
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 176
            color: Theme.background
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 2
                UiText { text: "Settings"; font.weight: Font.Medium; Layout.leftMargin: 8; Layout.bottomMargin: 8; Layout.topMargin: 4 }
                Section { name: "account"; label: "Account"; iconName: "user" }
                Section { name: "editor"; label: "Editor"; iconName: "edit" }
                Section { name: "collaboration"; label: "Collaboration"; iconName: "users" }
                Section { name: "network"; label: "Network"; iconName: "network" }
                Section { name: "packages"; label: "Packages and fonts"; iconName: "packageIcon" }
                Section { name: "latex"; label: "LaTeX"; iconName: "math"; visible: Workspace.latexEngine }
                Item { Layout.fillHeight: true }
            }
        }
        Hairline { vertical: true; Layout.fillHeight: true }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 20
            spacing: 14
            RowLayout {
                Layout.fillWidth: true
                UiText {
                    text: ({ account: "Account", editor: "Editor", collaboration: "Collaboration", network: "Network", packages: "Packages and fonts", latex: "LaTeX" })[dialog.page]
                    font.pixelSize: Theme.title
                    font.weight: Font.Medium
                    Layout.fillWidth: true
                }
                PButton { variant: "ghost"; iconName: "x"; implicitWidth: 28; onClicked: dialog.close(); Accessible.name: "Close" }
            }

            GridLayout {
                Layout.fillWidth: true // the page's width: long values wrap, not overflow
                visible: dialog.page === "account"
                columns: 2
                columnSpacing: 14
                rowSpacing: 10
                Field { text: "Name" }
                PTextField { Layout.fillWidth: true; placeholderText: Workspace.settings.shownName; text: dialog.s.name; onEditingFinished: dialog.s.name = text }
                Field { text: "Email" }
                PTextField { Layout.fillWidth: true; placeholderText: Workspace.settings.shownEmail; text: dialog.s.email; onEditingFinished: dialog.s.email = text }
                Field { text: "This device" }
                UiText { text: dialog.s.deviceKey.substring(0, 16) + "…"; font.family: Theme.monoFont; font.pixelSize: Theme.small; color: Theme.muted; Layout.topMargin: 7 }
                Note { text: "Left empty, your name and email come from git's configuration. Commits you write carry them as their author." }
            }

            GridLayout {
                Layout.fillWidth: true // the page's width: long values wrap, not overflow
                visible: dialog.page === "editor"
                columns: 2
                columnSpacing: 14
                rowSpacing: 10
                Field { text: "Font size" }
                PComboBox {
                    model: ["12", "13", "14", "15", "16", "18", "20"]
                    currentIndex: Math.max(0, model.indexOf(String(dialog.s.editorFontSize)))
                    onActivated: index => dialog.s.editorFontSize = Number(model[index])
                }
                Field { text: "Scrolling speed" }
                PComboBox {
                    objectName: "scrollSpeed"
                    // The wheel's lines a notch, and a touchpad's movement, times this (the
                    // source's scrolling; a value written in settings.json shows too).
                    readonly property var speeds: {
                        const presets = [50, 75, 100, 150, 200, 300, 400, 600]
                        const now = dialog.s.scrollSpeed
                        return presets.indexOf(now) < 0 ? presets.concat([now]).sort((a, b) => a - b) : presets
                    }
                    model: speeds.map(v => v + "%" + (v === 100 ? " (4 lines a notch of the wheel)" : ""))
                    currentIndex: speeds.indexOf(dialog.s.scrollSpeed)
                    onActivated: index => dialog.s.scrollSpeed = speeds[index]
                }
                Field { text: "Smooth scrolling" }
                PCheckBox { Layout.fillWidth: true; objectName: "smoothScrolling"; text: "A notch of the wheel glides rather than jumps"; checked: dialog.s.smoothScrolling; onToggled: dialog.s.smoothScrolling = checked }
                Field { text: "Long lines" }
                PCheckBox { Layout.fillWidth: true; text: "Wrap them to the editor's width"; checked: dialog.s.wrapLines; onToggled: dialog.s.wrapLines = checked }
                Field { text: "Brackets" }
                PCheckBox { Layout.fillWidth: true; text: "Type the closing bracket or quote with the opening one"; checked: dialog.s.closeBrackets; onToggled: dialog.s.closeBrackets = checked }
                Field { text: "Spelling" }
                SpellingSetting { Layout.fillWidth: true; settings: dialog.s }
                Field { text: "In the margin" }
                PCheckBox { Layout.fillWidth: true; text: "Colour lines by who wrote them"; checked: dialog.s.authorMargin; onToggled: dialog.s.authorMargin = checked }
                Field { text: "Bug reports" }
                PCheckBox { Layout.fillWidth: true; objectName: "bugReportsBox"; text: "Show a Record button: record what goes wrong, then describe it"; checked: dialog.s.bugReports; onToggled: dialog.s.bugReports = checked }
                Note { text: "Reports stay on this computer, in the bug-reports folder of typstuff's data folder (Help → Show bug reports)." }
            }

            GridLayout {
                Layout.fillWidth: true // the page's width: long values wrap, not overflow
                visible: dialog.page === "collaboration"
                columns: 2
                columnSpacing: 14
                rowSpacing: 10
                Field { text: "You appear as" }
                Flow {
                    spacing: 8
                    Layout.topMargin: 3
                    Layout.fillWidth: true
                    Avatar { name: Workspace.settings.shownName; person: Workspace.session.myColor }
                    UiText { text: Workspace.settings.shownName + " · " + Workspace.settings.shownEmail }
                    UiText { text: dialog.s.name === "" ? "from git config" : "from Account"; color: Theme.faint; font.pixelSize: Theme.small }
                }
                Field { text: "Autosave every" }
                PComboBox {
                    readonly property var values: [15, 30, 60, 120, 300]
                    model: ["15 seconds", "30 seconds", "1 minute", "2 minutes", "5 minutes"]
                    currentIndex: Math.max(0, values.indexOf(dialog.s.autosaveSeconds))
                    onActivated: index => dialog.s.autosaveSeconds = values[index]
                }
                Field { text: "Push after quiet" }
                PComboBox {
                    readonly property var values: [30, 60, 120, 300, 900]
                    model: ["30 seconds", "1 minute", "2 minutes", "5 minutes", "15 minutes"]
                    currentIndex: Math.max(0, values.indexOf(dialog.s.quietSeconds))
                    onActivated: index => dialog.s.quietSeconds = values[index]
                }
                Field { text: "Commits go to" }
                ColumnLayout {
                    Layout.topMargin: 7
                    Layout.fillWidth: true
                    spacing: 1
                    UiText { text: "the branch you have checked out" }
                    UiText { text: "Autosaves go to typstuff/live/" + (Workspace.branch !== "" ? Workspace.branch : "…"); color: Theme.faint; font.pixelSize: Theme.small }
                }
                Field { text: "Spelling" }
                SpellingSetting { Layout.fillWidth: true; settings: dialog.s }
                Field { text: "In the margin" }
                PCheckBox { Layout.fillWidth: true; text: "Colour lines by who wrote them"; checked: dialog.s.authorMargin; onToggled: dialog.s.authorMargin = checked }
                Field { text: "Cursors" }
                PCheckBox { objectName: "cursorNamesBox"; Layout.fillWidth: true; text: "Show others' names next to their cursors"; checked: dialog.s.cursorNames; onToggled: dialog.s.cursorNames = checked }
                Item { width: 1; height: 1 } // under "Cursors"
                PCheckBox { objectName: "cursorsInPagesBox"; Layout.fillWidth: true; text: "Show cursors on the pages"; checked: dialog.s.cursorsInPages; onToggled: dialog.s.cursorsInPages = checked }
                Field { text: "Layout" }
                PCheckBox { Layout.fillWidth: true; text: "Show one side at a time: the source or the pages, wherever the cursor is"; checked: dialog.s.oneSide; onToggled: dialog.s.oneSide = checked }
                Field { text: "When quitting" }
                PCheckBox { Layout.fillWidth: true; text: "Push what I wrote first (up to 15 s)"; checked: dialog.s.pushOnQuit; onToggled: dialog.s.pushOnQuit = checked }
                Note { text: "Pushing uses your own git credentials. If you can't push, you can still edit; someone who can will commit for you." }
            }

            GridLayout {
                Layout.fillWidth: true // the page's width: long values wrap, not overflow
                visible: dialog.page === "network"
                columns: 2
                columnSpacing: 14
                rowSpacing: 10
                Field { text: "Discovery servers" }
                PTextField { Layout.fillWidth: true; mono: true; placeholderText: "typstuff's defaults"; text: dialog.s.discovery; onEditingFinished: dialog.s.discovery = text }
                Field { text: "DHT bootstrap" }
                PTextField { Layout.fillWidth: true; mono: true; placeholderText: "bootstrap.jami.net:4222, …"; text: dialog.s.bootstrap; onEditingFinished: dialog.s.bootstrap = text }
                Field { text: "STUN servers" }
                PTextField { Layout.fillWidth: true; mono: true; placeholderText: "stun.cloudflare.com:3478, …"; text: dialog.s.stun; onEditingFinished: dialog.s.stun = text }
                Field { text: "TURN relay" }
                PTextField { Layout.fillWidth: true; mono: true; placeholderText: "user:password@host:port, or none"; text: dialog.s.turn; onEditingFinished: dialog.s.turn = text }
                Note { text: "Empty fields use typstuff's defaults. Changes apply to the next session you start; TYPSTUFF_* environment variables take precedence." }
            }

            GridLayout {
                Layout.fillWidth: true // the page's width: long values wrap, not overflow
                visible: dialog.page === "packages"
                columns: 2
                columnSpacing: 14
                rowSpacing: 10
                Field { text: "Packages" }
                PCheckBox { Layout.fillWidth: true; text: "Download @preview packages when a document imports them"; checked: dialog.s.allowDownloads; onToggled: dialog.s.allowDownloads = checked }
                Field { text: "Fonts" }
                PCheckBox { Layout.fillWidth: true; text: "Use the fonts installed on this computer"; checked: dialog.s.systemFonts; onToggled: dialog.s.systemFonts = checked }
                Note { text: "These apply the next time typstuff starts. Typst's own fonts are always available." }
            }

            GridLayout {
                Layout.fillWidth: true // the page's width: long values wrap, not overflow
                visible: dialog.page === "latex"
                columns: 2
                columnSpacing: 14
                rowSpacing: 10
                Field { text: "Engine" }
                PComboBox {
                    objectName: "latexProgram"
                    readonly property var values: ["pdflatex", "xelatex"]
                    model: ["pdfLaTeX", "XeLaTeX (system fonts, Unicode)"]
                    currentIndex: Math.max(0, values.indexOf(dialog.s.latexProgram))
                    onActivated: index => dialog.s.latexProgram = values[index]
                }
                Item { width: 1; height: 1 } // under "Engine"
                UiText { Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.faint; font.pixelSize: Theme.small; text: "For documents that do not name theirs with a first line % !TEX program = xelatex (or pdflatex)" }
                Field { text: "TeX Live" }
                PTextField {
                    id: texLive
                    objectName: "texLivePath"
                    Layout.fillWidth: true
                    mono: true
                    placeholderText: "The folder of tex, pdflatex… (empty: the PATH's)"
                    text: dialog.s.texLivePath
                    onEditingFinished: dialog.s.texLivePath = text.trim()
                }
                Item { width: 1; height: 1 } // under "TeX Live"
                UiText {
                    objectName: "texLiveFound"
                    readonly property string found: Workspace.texLiveIn(texLive.text)
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.small
                    color: found !== "" ? Theme.muted : Theme.warningText
                    text: found !== "" ? "Found in " + found
                        : texLive.text.trim() !== "" ? "No tex in that folder"
                        : "Not found: install TeX Live (texlive on most systems), or let LaTeX's packages be downloaded below"
                }
                Field { text: "Without TeX Live" }
                PCheckBox { objectName: "shelfDownloads"; Layout.fillWidth: true; text: "Download LaTeX's packages from Shelf (shelf.phitex.org) as a document needs them"; checked: dialog.s.shelfDownloads; onToggled: dialog.s.shelfDownloads = checked }
                Field { text: "Box warnings" }
                PCheckBox { objectName: "boxWarnings"; Layout.fillWidth: true; text: "List TeX's overfull and underfull boxes with the other warnings"; checked: dialog.s.boxWarnings; onToggled: dialog.s.boxWarnings = checked }
                Note { text: "The engine, the TeX Live folder and Shelf apply the next time typstuff starts. TeX Live is recommended: with Shelf, pdfLaTeX works without installing anything, but XeLaTeX needs TeX Live's fonts." }
            }
            Item { Layout.fillHeight: true }
        }
    }
}
