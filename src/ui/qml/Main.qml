import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import Typstuff
import "ErrorSteps.js" as ErrorSteps

ApplicationWindow {
    id: window
    width: 1400
    height: 900
    minimumWidth: 960
    minimumHeight: 600
    visible: true
    title: Workspace.isOpen ? Workspace.title + " — typstuff" : "typstuff"
    color: Theme.surface
    font.family: Theme.sansFont
    font.pixelSize: Theme.body

    property string currentFile: ""
    property string panel: "files" // files, outline, search, style, history, ai
    // The side panel can be put away for room: a click on its open tab hides it, any tab (or
    // anything that shows a panel) brings it back.
    property bool sidebarOpen: true

    // The cursor is shared by the source and the pages but active (blinking, typed into) on one
    // side. Each switch shows my name by it on both sides for a moment.
    property string cursorSide: "source"
    property bool nameShown: false
    function setCursorSide(side) {
        if (side === cursorSide)
            return
        cursorSide = side
        // Whose cursor it is matters only with others in the session; alone it would just
        // cover the text.
        nameShown = Workspace.session.people.length > 0
        nameTimer.restart()
        if (side === "page") {
            preview.motion.toShownText(preview.myCarets)
            Qt.callLater(preview.revealCursor) // once the pages are laid out, if they just appeared
        }
        else
            editor.ensureCursorVisible(3)
        editor.forceEditorFocus() // typing goes through the editor either way (or the lens)
        if (windows)
            (side === "page" ? pagesWindow : window).requestActivate()
    }
    function toggleCursorSide() {
        if (cursorSide === "source")
            compileIfUnused()
        setCursorSide(cursorSide === "page" ? "source" : "page")
    }
    // Ctrl+Enter from a Typst file the compiled document does not use (not the main file, not
    // included, imported or read by it): that file becomes the one compiled, so that its pages
    // are there to go to. The cursor is shown on them once they are.
    property bool revealWhenPlaced: false
    function compileIfUnused() {
        const path = currentFile
        if (!Workspace.canBeMainFile(path) || path === Workspace.mainFile || Workspace.previewing !== ""
                || Workspace.compileUses(path))
            return
        Workspace.mainFile = path
        revealWhenPlaced = true
        const notice = "Now compiling " + path + ", which the document did not use."
        Workspace.notify(notice)
        noticeTimer.notice = notice
        noticeTimer.restart()
    }
    Timer {
        id: noticeTimer
        property string notice
        interval: 4000
        onTriggered: if (Workspace.message === notice) Workspace.dismissMessage()
    }
    Connections {
        target: Workspace.carets
        function onCaretsChanged() {
            if (!Workspace.carets.carets.some(c => c.mine))
                return
            if (window.revealWhenPlaced) {
                window.revealWhenPlaced = false
                preview.revealCursor()
            }
            if (window.showPlaceWhenPlaced) { // a reopened project's place, on its first pages
                window.showPlaceWhenPlaced = false
                preview.showPlace(window.currentFile, editor.cursorPosition)
            }
        }
    }
    property bool showPlaceWhenPlaced: false
    // Where the person is editing, kept a second after it settles and on closing, so that the
    // project opens there next time.
    function rememberPlace() {
        if (Workspace.isOpen && currentFile !== "")
            Workspace.rememberPlace(currentFile, editor.cursorPosition, cursorSide)
    }
    Timer { id: placeTimer; interval: 1000; onTriggered: window.rememberPlace() }
    onCurrentFileChanged: placeTimer.restart()
    onCursorPositionChanged: placeTimer.restart()
    onCursorSideChanged: placeTimer.restart()
    onClosing: rememberPlace()
    // One side at a time: only the side where the cursor is active shows (not in History, which
    // needs both).
    readonly property bool oneSide: Workspace.settings.oneSide && !windows && panel !== "history"
    // Separate windows: the pages in a window of their own, which comes to the front when the
    // cursor goes to the pages (and the source's when it comes back).
    readonly property bool windows: Workspace.settings.pagesWindow
    Timer { id: nameTimer; interval: 2000; onTriggered: window.nameShown = false }
    onActiveChanged: if (active && windows) setCursorSide("source")
    readonly property int cursorPosition: editor.cursorPosition
    // For the app's tests (tests/app): the parts they drive and check.
    readonly property alias editorPane: editor
    readonly property alias previewPane: preview
    readonly property alias pagesWindowItem: pagesWindow
    readonly property alias pdfDialogItem: pdfDialog // for the app's tests
    readonly property alias settingsDialogItem: settingsDialog
    readonly property alias paletteItem: palette
    readonly property alias sidePanelItem: sidePanel

    // Opens a file, at a position if given. A jump (outline, search, Go to) brings the place into
    // view on both sides; a click on the pages (clicked) only moves the cursor, the views
    // scrolling no more than it takes to keep it in sight, as in any editor.
    // Go to definition: to the place (its line flashing) or file; Typst's own functions have
    // no place in the project.
    function goToDefinition(definition) {
        if (definition.kind === "std") {
            editor.showToast(definition.name + " is one of Typst's own functions: its parameters show in its parentheses")
            return
        }
        const from = here()
        const position = definition.kind === "place" ? definition.start : 0
        if (!openFile(definition.path, position))
            return
        Qt.callLater(() => editor.flashAt(position))
        editor.showToast("From " + from.file + ", line " + from.line + " · Alt+Left to go back")
    }
    // Where the editor is, as a place for the history.
    function here() {
        return { file: currentFile, position: editor.cursorPosition,
                 line: currentFile !== "" ? Workspace.lineOf(currentFile, editor.cursorPosition) : 0 }
    }
    property bool navigating: false // going back or forward: not a jump of its own
    // From the outline (toText): a place that shows nothing on the pages, as a #slide( call's
    // start, gives way to the first text after it, so the cursor and the pages are on that slide.
    // A package's file is never opened (it is not the project's, there is nothing to type in):
    // false then.
    function openFile(path, position, clicked, toText) {
        if (ErrorSteps.inPackage(path)) {
            editor.showToast(path + " is a file of a package: it is not opened here")
            return false
        }
        if (!navigating && Workspace.isOpen && (path !== currentFile || position !== undefined))
            places.jumped(here(), { file: path, position: position === undefined ? -1 : position,
                                    line: position === undefined ? undefined : Workspace.lineOf(path, position) })
        currentFile = path
        if (panel === "history")
            panel = "files"
        if (position === undefined) {
            editor.forceEditorFocus()
            Qt.callLater(() => preview.showPlace(path, editor.cursorPosition)) // the pages follow, to its place
        } else if (clicked) {
            Qt.callLater(() => { editor.setCursor(position); editor.ensureCursorVisible(3) })
        } else {
            const shown = toText ? preview.shownFrom(path, position) : position
            Qt.callLater(() => editor.showPosition(shown))
            Qt.callLater(() => preview.showPlace(path, shown)) // the pages go there too
        }
        return true
    }
    // The AI panel (docs/ai.md, "The conversation"): a message sent at once with the cursor and
    // the selection, or the box with a draft to finish.
    function askAi(message) {
        showPanel("ai")
        Workspace.ai.ask(message, currentFile, editor.cursorPosition, editor.hasSelection ? editor.selectedText : "")
    }
    function composeAi(draft) {
        showPanel("ai")
        Qt.callLater(() => sidePanel.aiPanel.compose(draft))
    }
    // An error to fix: sent with its place and its text as the selection.
    function askAiToFix(diagnostic, message) {
        showPanel("ai")
        Workspace.ai.askToFix(message, diagnostic.path, diagnostic.start, diagnostic.end)
    }
    function showPanel(name) {
        panel = name
        sidebarOpen = true
    }
    function railChosen(name) {
        if (name === panel && sidebarOpen)
            sidebarOpen = false
        else
            showPanel(name)
    }
    // Ctrl+Shift+F: the search pane, its field ready; a selection on one line becomes the query.
    function find(query) {
        showPanel("search")
        const selected = editor.selectedText
        Qt.callLater(() => sidePanel.find(query !== undefined ? query
                                          : selected.indexOf("\n") < 0 && selected.indexOf("\u2029") < 0 ? selected : ""))
    }

    onPanelChanged: {
        if (panel !== "history") {
            Workspace.exitPreview()
            Workspace.history.clearSelection()
        }
    }

    Connections {
        target: Workspace
        function onAboutToOpen() { window.rememberPlace() }
        // Back where the person was when they last left this project, if it was kept; else the
        // main file (or the first).
        function onOpened() {
            window.panel = "files"
            const place = Workspace.lastPlace()
            if (place.file === undefined) {
                window.currentFile = Workspace.files.indexOf(Workspace.mainFile) >= 0
                        ? Workspace.mainFile : (Workspace.files.length > 0 ? Workspace.files[0] : "")
                return
            }
            window.currentFile = place.file
            Qt.callLater(() => editor.showPosition(place.position))
            window.showPlaceWhenPlaced = true
            if (place.side === "page")
                Qt.callLater(() => window.setCursorSide("page"))
        }
        // The file being edited was deleted: the editor goes to the main file (or the first).
        function onFilesChanged() {
            if (window.currentFile !== "" && Workspace.files.indexOf(window.currentFile) < 0)
                window.currentFile = Workspace.files.indexOf(Workspace.mainFile) >= 0
                        ? Workspace.mainFile : (Workspace.files.length > 0 ? Workspace.files[0] : "")
        }
        function onJumpTo(path, position) { window.openFile(path, position) }
        function onClickedTo(path, position, onText) {
            // By an equation: after it, or into it (ClickPlaces.js).
            const at = preview.motion.clickTarget(path, position, onText)
            preview.motion.clickedTo(path, at)
            window.openFile(path, at, true)
        }
    }

    FolderDialog {
        id: folderDialog
        title: "Open a project folder"
        onAccepted: Workspace.openFolder(selectedFolder.toString())
    }
    ImageImport { id: imageDialog; onChosen: (path, width) => editor.insertFigure(path, width) }
    PdfExport { id: pdfDialog; editor: editor }
    SaveNotice { id: saveNotice; objectName: "saveNotice"; editor: editor }
    FolderRefresh { objectName: "folderRefresh"; window: window }
    CloseProject { id: closer; objectName: "closeProject" }

    Shortcut { context: Qt.ApplicationShortcut; sequences: [StandardKey.Open]; onActivated: folderDialog.open() }
    PagesWindow {
        id: pagesWindow
        editor: editor
        visible: window.windows && Workspace.isOpen
        showToolbar: window.panel !== "history" && window.currentFile !== ""
        onFigureRequested: imageDialog.open()
        onClosed: Workspace.settings.pagesWindow = false
        onActiveChanged: if (active) window.setCursorSide("page")
    }
    FormatShortcuts {
        editor: editor
        active: Workspace.isOpen && window.panel !== "history" && window.currentFile !== ""
    }
    SlideKeys { editor: editor; active: Workspace.isOpen && window.panel !== "history" && Workspace.languageOf(window.currentFile).slides }
    Shortcut { context: Qt.ApplicationShortcut; sequences: [StandardKey.ZoomIn, "Ctrl+="]; enabled: Workspace.isOpen; onActivated: window.menuAction("zoom-in") }
    Shortcut { context: Qt.ApplicationShortcut; sequences: [StandardKey.ZoomOut]; enabled: Workspace.isOpen; onActivated: window.menuAction("zoom-out") }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+0"; enabled: Workspace.isOpen; onActivated: window.menuAction("zoom-reset") }
    Shortcut { context: Qt.ApplicationShortcut; sequences: [StandardKey.Save]; enabled: Workspace.isOpen; onActivated: saveNotice.save() }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+K"; enabled: Workspace.isOpen; onActivated: palette.open() }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+E"; enabled: Workspace.isOpen; onActivated: pdfDialog.open() }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+,"; onActivated: settingsDialog.open() }
    FindKeys { id: findKeys; findBar: editor.findBar; searchPanel: sidePanel.searchPanelItem; active: Workspace.isOpen; onAction: name => window.menuAction(name) }
    KeyReach { window: window; rail: rail; sidePanel: sidePanel; editor: editor; topBar: topBar; active: Workspace.isOpen }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+\\"; enabled: Workspace.isOpen; onActivated: window.menuAction("next-layout") }
    Shortcut { context: Qt.ApplicationShortcut; sequences: ["Ctrl+Return", "Ctrl+Enter"]; enabled: Workspace.isOpen; onActivated: window.toggleCursorSide() }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+Shift+H"; enabled: Workspace.isOpen; onActivated: window.showPanel("history") }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+Shift+A"; enabled: Workspace.isOpen; onActivated: window.composeAi("") }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Ctrl+Tab"; enabled: Workspace.isOpen; onActivated: fileSwitcher.step(1) }
    Shortcut { context: Qt.ApplicationShortcut; sequences: ["Ctrl+Shift+Tab", "Ctrl+Backtab"]; enabled: Workspace.isOpen; onActivated: fileSwitcher.step(-1) }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Alt+Left"; enabled: Workspace.isOpen; onActivated: historyPopup.step(-1) }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Alt+Right"; enabled: Workspace.isOpen; onActivated: historyPopup.step(1) }
    // The dock along the pages: the step out or in from the one shown.
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Alt+Shift+Up"; enabled: Workspace.isOpen && window.cursorSide === "page"; onActivated: preview.pageDock.step(-1) }
    Shortcut { context: Qt.ApplicationShortcut; sequence: "Alt+Shift+Down"; enabled: Workspace.isOpen && window.cursorSide === "page"; onActivated: preview.pageDock.step(1) }
    PlaceHistory {
        id: places
        objectName: "placeHistory"
        onGo: (file, position) => {
            window.navigating = true
            window.openFile(file, position < 0 ? undefined : position)
            window.navigating = false
        }
    }
    HistoryPopup {
        id: historyPopup
        objectName: "historyPopup"
        history: places
        onPicked: steps => places.step(steps < 0 ? -1 : 1, Math.abs(steps), window.here())
        onClosed: editor.forceEditorFocus()
    }
    FileSwitcher {
        id: fileSwitcher
        objectName: "fileSwitcher"
        current: window.currentFile
        cursorRect: () => window.cursorSide === "source" ? editor.cursorRectIn(parent) : null
        onPicked: path => window.openFile(path)
        onClosed: editor.forceEditorFocus()
    }

    Welcome {
        anchors.fill: parent
        visible: !Workspace.isOpen
        onOpenRequested: folderDialog.open()
        onCloneRequested: cloneDialog.open()
        onJoinRequested: joinDialog.open()
        onNewProjectRequested: newProjectDialog.open()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        visible: Workspace.isOpen

        TopBar {
            id: topBar
            Layout.fillWidth: true
            currentFile: window.currentFile
            cursorPosition: window.cursorPosition
            onMenuAction: action => window.menuAction(action)
            onKeysLeft: editor.forceEditorFocus()
            onShareRequested: shareDialog.open()
            oneSide: window.oneSide
            sidebarOpen: window.sidebarOpen
            side: window.cursorSide
            onSideSwitchRequested: window.toggleCursorSide()
            onBadgeClicked: badge => pushPopover.openAt(badge)
            onBadgeHovered: (badge, on) => pushPopover.hoverAnchor(badge, on)
            onAiRequested: button => aiPopover.openAt(button)
            canBack: places.canBack
            canForward: places.canForward
            onBackRequested: places.step(-1, 1, window.here())
            onForwardRequested: places.step(1, 1, window.here())
        }
        FormatBar {
            id: formatBar
            Layout.fillWidth: true
            // Kept (greyed) while History shows, so that nothing below it moves under the mouse.
            visible: Workspace.isOpen && window.currentFile !== ""
            enabled: window.panel !== "history"
            editor: editor
            onFigureRequested: imageDialog.open()
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Rail {
                id: rail
                Layout.fillHeight: true
                current: window.sidebarOpen ? window.panel : ""
                onChosen: name => window.railChosen(name)
                onSettingsRequested: settingsDialog.open()
            }
            Hairline { vertical: true; Layout.fillHeight: true }

            SidePanel {
                id: sidePanel
                editor: editor
                visible: window.sidebarOpen
                Layout.fillHeight: true
                Layout.preferredWidth: window.panel === "ai" ? Math.max(320, resizer.panelWidth) : resizer.panelWidth
                panel: window.panel
                currentFile: window.currentFile
                onFileChosen: (path, position) => window.openFile(path, position, false, true)
                onSearchDismissed: editor.forceEditorFocus()
                onMatchChosen: (path, position, length, keepKeys) => {
                    window.openFile(path, position)
                    Qt.callLater(() => editor.select(position, position + length))
                    if (keepKeys)
                        Qt.callLater(() => sidePanel.find())
                }
            }
            PanelResizer { id: resizer; panel: sidePanel; Layout.fillHeight: true; visible: window.sidebarOpen }

            SplitView {
                id: split
                Layout.fillHeight: true
                Layout.fillWidth: true
                orientation: Qt.Horizontal
                handle: Rectangle {
                    implicitWidth: 1
                    color: SplitHandle.hovered || SplitHandle.pressed ? Theme.borderStrong : Theme.border
                    containmentMask: Item { x: -3; width: 7; height: 100000 } // easier to grab than 1 px
                }
                Item {
                    SplitView.preferredWidth: split.width * 0.55
                    SplitView.minimumWidth: 320
                    SplitView.fillWidth: window.oneSide || window.windows
                    EditorPane {
                        id: editor
                        anchors.fill: parent
                        completionsDock: preview.pageDock.toolArea
                        onDefinitionChosen: definition => window.goToDefinition(definition)
                        onReferenceChosen: (path, position) => window.openFile(path, position)
                        visible: window.panel !== "history"
                        path: window.currentFile
                        side: window.cursorSide
                        nameShown: window.nameShown
                        onToggleSideRequested: window.toggleCursorSide()
                        onSideRequested: side => window.setCursorSide(side)
                        onVerticalMove: (direction, select) => preview.motion.vertical(direction, select)
                        onHorizontalMove: (direction, select) => preview.motion.horizontal(direction, select)
                        onLineEdge: (direction, select) => preview.motion.lineEdge(direction, select)
                        onDocumentEdge: (direction, select) => preview.motion.documentEdge(direction, select, preview.pageList.count)
                        onScreenMove: (direction, select) => preview.screenStep(direction, select)
                    }
                    CommitDetail {
                        anchors.fill: parent
                        visible: window.panel === "history"
                    }
                    // With one side at a time, the pages cover the editor while they are the
                    // active side; the editor stays laid out underneath, holding the keyboard.
                    Item {
                        id: pagesOver
                        anchors.fill: parent
                        z: 5
                        opacity: window.oneSide && window.cursorSide === "page" ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                    }
                }
                Item {
                    id: previewBox
                    visible: !window.oneSide && !window.windows
                    SplitView.fillWidth: !window.oneSide && !window.windows
                    SplitView.minimumWidth: 300
                    PreviewPane {
                        id: preview
                        parent: window.windows ? pagesWindow.contentArea : window.oneSide ? pagesOver : previewBox
                        anchors.fill: parent
                        editor: editor
                        side: window.cursorSide
                        nameShown: window.nameShown
                        onSideRequested: side => window.setCursorSide(side)
                        onToggleSideRequested: window.toggleCursorSide()
                        onSelectUnitInSource: (path, position, unit) => {
                            if (path !== window.currentFile) {
                                window.openFile(path)
                                Qt.callLater(() => editor.selectUnitAt(position, unit))
                            } else {
                                editor.selectUnitAt(position, unit)
                            }
                        }
                        onSelectInSource: (path, anchor, position) => {
                            if (path !== window.currentFile) {
                                window.openFile(path)
                                Qt.callLater(() => editor.selectRange(anchor, position))
                            } else {
                                editor.selectRange(anchor, position)
                            }
                        }
                    }
                }
            }
        }
    }

    ShareDialog { id: shareDialog; onNetworkSettingsRequested: { close(); settingsDialog.openPage("network") } }
    PushPopover { id: pushPopover; objectName: "pushPopover" }
    AiPopover {
        id: aiPopover
        objectName: "aiPopover"
        onGoTo: (path, position) => window.openFile(path, position)
        onConversationWanted: window.showPanel("ai")
        // The assistant asks permission: shown from the AI button unless the AI panel shows it.
        Connections {
            target: Workspace.ai
            function onPermissionWanted() {
                if (window.panel !== "ai" && !aiPopover.visible)
                    aiPopover.openAt(topBar.aiButton)
            }
        }
    }
    SettingsDialog { id: settingsDialog }
    CommandPalette {
        id: palette
        editor: editor
        onFileChosen: (path, position) => window.openFile(path, position)
        onCommand: action => window.menuAction(action)
        onSearchWanted: text => window.find(text)
    }
    CloneDialog { id: cloneDialog }
    JoinDialog { id: joinDialog }
    NewProjectDialog { id: newProjectDialog; objectName: "newProjectDialog" }
    AboutDialog { id: aboutDialog }
    NewFileDialog { id: newFileDialog; onCreated: path => window.openFile(path) }
    BugReporter { window: window; editor: editor; preview: preview }
    DevReloader { window: window; editor: editor; preview: preview }

    function menuAction(action) {
        switch (action) {
        case "open": folderDialog.open(); break
        case "clone": cloneDialog.open(); break
        case "join": joinDialog.open(); break
        case "new": newFileDialog.open(); break
        case "push": saveNotice.save(); break
        case "pdf": pdfDialog.open(); break
        case "settings": settingsDialog.open(); break
        case "share": shareDialog.open(); break
        case "leave": Workspace.session.leave(); break
        case "history":
            window.showPanel("history")
            Qt.callLater(() => {
                const first = Workspace.history.groups[0]?.commits[0]
                if (first) { Workspace.history.select(first.hash); Workspace.previewCommit(first.hash) }
            })
            break
        case "file-menu": topBar.openMenu("file"); break
        case "historyFile": Workspace.history.file = window.currentFile; Workspace.history.filter = 1; window.showPanel("history"); break
        case "outline": window.showPanel("outline"); break
        case "search": window.find(); break
        case "files": window.showPanel("files"); break
        case "sidebar": window.sidebarOpen = !window.sidebarOpen; break
        case "palette": palette.open(); break
        case "go-to": window.cursorSide === "page" ? preview.pageDock.typePage() : findKeys.goToLine.open(); break
        case "reveal": window.setCursorSide("page"); break
        case "format-bullet": case "format-numbered": case "format-heading1": case "format-heading2":
        case "format-heading3": case "format-paragraph": editor.format(action.slice("format-".length)); break
        case "single-page": Workspace.settings.singlePage = true; break
        case "continuous-pages": Workspace.settings.singlePage = false; break
        case "dock-out": preview.pageDock.step(-1); break
        case "dock-in": preview.pageDock.step(1); break
        case "slide-next": case "slide-previous": preview.pageDock.slideMap.go(action === "slide-next" ? 1 : -1); break
        // Zooming acts on the active side: the source's font, or the pages.
        case "zoom-in": window.cursorSide === "page" ? preview.zoomBy(1) : editor.zoomBy(1); break
        case "zoom-out": window.cursorSide === "page" ? preview.zoomBy(-1) : editor.zoomBy(-1); break
        case "zoom-reset":
            if (window.cursorSide === "page")
                preview.zoom = 1
            else
                Workspace.settings.editorFontSize = 14 // the default
            break
        case "layout-split": Workspace.settings.oneSide = false; Workspace.settings.pagesWindow = false; break
        case "layout-one": Workspace.settings.oneSide = true; Workspace.settings.pagesWindow = false; break
        case "layout-windows": Workspace.settings.oneSide = false; Workspace.settings.pagesWindow = true; break
        // Ctrl+\: side by side, then one side at a time, then separate windows, and round again.
        case "next-layout":
            window.menuAction(Workspace.settings.pagesWindow ? "layout-split"
                              : Workspace.settings.oneSide ? "layout-windows" : "layout-one")
            break
        case "margin": Workspace.settings.authorMargin = !Workspace.settings.authorMargin; break
        case "about": aboutDialog.open(); break
        case "docs": Qt.openUrlExternally(Workspace.language.id === "latex" ? "https://www.latex-project.org/help/documentation/"
                                                                           : "https://typst.app/docs/"); break
        case "undo": editor.undo(); break
        case "redo": editor.redo(); break
        case "cut": editor.cut(); break
        case "copy": editor.copy(); break
        case "paste": editor.paste(); break
        case "find": case "replace": window.setCursorSide("source"); editor.findBar.open(action === "replace"); break
        case "move-up": editor.sourceText.moveLines(-1, window.cursorSide === "page"); break
        case "move-down": editor.sourceText.moveLines(1, window.cursorSide === "page"); break
        case "comment": if (window.cursorSide === "source") editor.sourceText.toggleComment(); break
        case "spelling-next": case "spelling-previous": editor.spelling.step(action === "spelling-next" ? 1 : -1); break
        case "parameters": if (window.cursorSide === "source") editor.paramCard.toggle(); break
        case "close": closer.ask(); break
        case "quit": Qt.quit(); break
        default: formatBar.inserts.run(action) // Insert's actions, and those on slides
        }
    }

    // Messages from the workspace: errors opening, saving or exporting. One goes after a while
    // (or on a click), so that it never covers the status bar for good.
    Connections {
        target: Workspace
        function onMessageChanged() { if (Workspace.message !== "") messageTimer.restart() }
    }
    Timer { id: messageTimer; objectName: "messageTimer"; interval: 10000; onTriggered: Workspace.dismissMessage() }
    Rectangle {
        objectName: "workspaceMessage"
        visible: Workspace.message !== "" || Workspace.busyMessage !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        width: Math.min(parent.width - 48, messageText.implicitWidth + 48)
        height: messageText.implicitHeight + 20
        radius: Theme.radius
        color: Theme.ink
        z: 10
        UiText {
            id: messageText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.parent.width - 96)
            wrapMode: Text.Wrap
            text: Workspace.busyMessage !== "" ? Workspace.busyMessage : Workspace.message
            color: Theme.surface
        }
        TapHandler { onTapped: Workspace.dismissMessage() }
    }

    // For screenshots of each screen (TYPSTUFF_SCREEN), once the window has its size.
    Timer {
        running: Workspace.startupScreen() !== ""
        interval: 800
        onTriggered: window.showStartupScreen()
    }
    // TYPSTUFF_JOIN joins a session's code as soon as the project is open (for trying).
    Timer {
        running: Workspace.startupJoinCode() !== "" && Workspace.isOpen
        interval: 300
        onTriggered: Workspace.session.join(Workspace.startupJoinCode())
    }
    function showStartupScreen() {
        switch (Workspace.startupScreen()) {
        case "history":
            window.showPanel("history")
            Qt.callLater(() => {
                const first = Workspace.history.groups[0]?.commits[0]
                if (first) { Workspace.history.select(first.hash); Workspace.previewCommit(first.hash) }
            })
            break
        case "file-menu": topBar.openMenu("file"); break
        case "outline": window.showPanel("outline"); break
        case "search": window.find("tensor"); break
        case "conflict": window.openFile("notes.typ"); break
        case "problems": window.openFile("notes.typ"); editor.showProblems(); break
        case "share": shareDialog.open(); break
        case "push": pushPopover.openDetached(); break
        case "settings": settingsDialog.openPage("collaboration"); break
        case "palette": palette.open(); break
        case "clone": cloneDialog.open(); break
        case "join": joinDialog.open(); break
        case "about": aboutDialog.open(); break
        case "share-active": Workspace.session.start(); shareDialog.open(); break
        case "cursor":
            window.openFile("main.typ")
            Qt.callLater(() => { editor.selectText("section by", true); preview.revealCursor() })
            break
        case "select-notes":
            window.openFile("notes.typ")
            Qt.callLater(() => editor.selectText("same multi-index", false, "used heavily"))
            break
        case "selection":
            window.openFile("main.typ")
            Qt.callLater(() => editor.selectText("two papers claiming", false))
            break
        }
    }
}
