import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff
import "ParamPlace.js" as ParamPlace
import "Snippets.js" as Snippets
import "BlockPlaces.js" as BlockPlaces
import "CompletionTriggers.js" as CompletionTriggers
import "LatexInserts.js" as LatexInserts
import "Wheel.js" as Wheel

// The editor for one file: the margin with line numbers and authors, the text with others'
// cursors and any merge conflicts, completions, and the status strip under it. The cursor is
// shared with the pages: it blinks here only while this side is the active one (side), and
// while the pages are, Up and Down move by the pages' lines (verticalMove).
Rectangle {
    id: pane
    color: Theme.surface
    property alias path: binding.path
    // The file's language: its marks and which features it has (language_map.hpp).
    readonly property var language: binding.language
    // The text's structure for the preview's cards: inspect(position), spacers(), setRules().
    readonly property TypstEditor source: binding
    property int nextConflict: 0
    // Read again when the selection changes too: select all moves the cursor without saying so.
    readonly property int cursorPosition: area.selectionStart >= 0 && area.selectionEnd >= 0 ? area.cursorPosition : 0
    property string side: "source" // where the cursor is active: "source" or "page"
    // Just come to the source (Ctrl+Enter, a click from the pages): a call's parameters are not
    // offered until a key is pressed or the cursor moves here, so they do not cover the code.
    property bool arrived: false
    onSideChanged: arrived = side === "source"
    property bool nameShown: false // my name by the cursor, for a moment after a switch

    // Ctrl+Enter: the other side becomes the active one.
    signal toggleSideRequested()
    // A click here: this side becomes active, or with Ctrl the pages.
    signal sideRequested(string side)
    // While the pages are active, the arrows, Home and End move as the pages show the text
    // (the preview does it): Up and Down by the pages' lines, Left and Right to where the
    // cursor visibly moves, Home and End to the ends of the pages' line.
    signal verticalMove(int direction, bool select)
    signal horizontalMove(int direction, bool select)
    signal lineEdge(int direction, bool select)
    // Ctrl+Home (-1) and Ctrl+End (1) on the pages: the first text of the first page, the last
    // of the last.
    signal documentEdge(int direction, bool select)
    // PgUp (-1) and PgDown (1) while the pages are the active side: a screen of the pages.
    signal screenMove(int direction, bool select)
    // The text changed (by anyone).
    signal contentChanged()
    signal slideEdited() // a whole slide changed (SlideCommands): the pages show the cursor's
    // Go to definition (Ctrl+click, F12) and to a label's references (F8): Main jumps.
    signal definitionChosen(var definition)
    signal referenceChosen(string path, int position)
    function flashAt(position) { nav.flash(position) }
    function showToast(text, actions) { toast.show(text, actions) }
    readonly property alias navigation: nav
    readonly property alias errorMarks: errorMarks
    // One thing at a time by the cursor: while completions are open, nothing else; and the
    // errors the cursor is on wait for a pause in typing (a name half typed is an error).
    readonly property bool typing: typingPause.running
    readonly property bool completionsOpen: completions.visible
    readonly property real completionsHeight: completions.height // the dock fits the list
    readonly property bool cardsQuiet: !typing && !completions.visible
    Timer { id: typingPause; interval: 1000 }

    function textRange(from, to) { return area.getText(Math.max(0, from), Math.min(to, area.length)) }
    function replaceRange(from, to, text) { binding.replaceRange(from, to, text) }
    readonly property bool hasSelection: area.selectionStart !== area.selectionEnd
    readonly property int selectionStart: area.selectionStart
    readonly property int selectionEnd: area.selectionEnd
    readonly property int length: area.length
    // Selects from anchor to the cursor at position (which may come first).
    function select(anchor, position) { area.select(anchor, position) }
    // The text cursor's rectangle in another item's coordinates: {x, y, height}.
    function cursorRectIn(item) {
        const r = area.cursorRectangle
        const point = area.mapToItem(item, r.x, r.y)
        return { x: point.x, y: point.y, height: r.height }
    }
    function setCursor(position) { area.cursorPosition = Math.max(0, Math.min(position, area.length)) }
    function moveCursor(position, select) {
        if (select)
            area.moveCursorSelection(position, TextEdit.SelectCharacters)
        else
            setCursor(position)
    }
    // With lines (arriving from the pages, from another file), also when it is that many lines
    // or fewer from an edge: then it has the lines around it in view.
    function ensureCursorVisible(lines) {
        const r = area.positionToRectangle(area.cursorPosition)
        const margin = (lines ?? 0) * r.height
        if (r.y < flick.contentY + margin || r.y + r.height > flick.contentY + flick.height - margin)
            flick.contentY = Math.max(0, Math.min(r.y - flick.height / 3, flick.contentHeight - flick.height))
    }
    // PgUp and PgDown in the source: the view and the cursor a screen up or down, the cursor
    // keeping its place in the view.
    function screenStep(direction, select) {
        const r = area.positionToRectangle(area.cursorPosition)
        const step = Math.max(r.height, flick.height - 2 * r.height)
        const y = r.y + r.height / 2 + direction * step
        const target = y < 0 ? 0 : y > area.contentHeight ? area.length : area.positionAt(r.x, y)
        flick.contentY = Math.max(0, Math.min(flick.contentY + direction * step, flick.contentHeight - flick.height))
        moveCursor(target, select)
    }
    // The wheel: the view `delta` pixels up (down when negative), within the text, at once or
    // gliding (after the notches already on their way).
    function wheelScroll(delta, smooth) {
        const highest = Math.max(0, flick.contentHeight - flick.height)
        const from = glide.running ? glide.to : flick.contentY
        const to = Math.max(0, Math.min(from - delta, highest))
        glide.stop()
        if (!smooth) {
            flick.contentY = to
            return
        }
        glide.from = flick.contentY
        glide.to = to
        glide.start()
    }
    // The cursor keys that move differently from a plain text editor; true when handled.
    function moveKey(event) {
        const control = (event.modifiers & Qt.ControlModifier) !== 0
        const select = (event.modifiers & Qt.ShiftModifier) !== 0
        const vertical = event.key === Qt.Key_Up || event.key === Qt.Key_Down
        const direction = event.key === Qt.Key_Down || event.key === Qt.Key_Right || event.key === Qt.Key_End
                          || event.key === Qt.Key_PageDown ? 1 : -1
        if ((event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) && !control) {
            if (side === "page")
                screenMove(direction, select)
            else
                screenStep(direction, select)
            return true
        }
        const edge = event.key === Qt.Key_Home || event.key === Qt.Key_End
        if (vertical && control)
            paragraphMove(direction, select)
        else if (edge && side !== "page" && !control)
            sourceText.lineEdge(direction, select)
        else if (edge && side === "page" && control)
            documentEdge(direction, select)
        else if (side !== "page" || control)
            return false
        else if (vertical)
            verticalMove(direction, select)
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right)
            horizontalMove(direction, select)
        else if (event.key === Qt.Key_Home || event.key === Qt.Key_End)
            lineEdge(direction, select)
        else
            return false
        return true
    }
    readonly property TextEdit textArea: area
    readonly property SourceText sourceText: SourceText { area: pane.textArea; replaceRange: pane.replaceRange; closeBrackets: Workspace.settings.closeBrackets; language: pane.language }
    readonly property PageKeys pageKeys: PageKeys { editor: pane }
    function unitBounds(position, unit) { return sourceText.unitBounds(position, unit) }
    function paragraphMove(direction, select) { sourceText.paragraphFrom(direction, select) }
    // Whole words or lines from the one at anchor to the one at position (a double or triple
    // click, then a drag), with the keyboard here.
    function selectUnits(anchor, position, unit) {
        const a = unitBounds(anchor, unit)
        const b = unitBounds(position, unit)
        if (position >= anchor)
            area.select(a.from, b.to)
        else
            area.select(a.to, b.from)
        area.forceActiveFocus()
        ensureCursorVisible()
    }
    function selectUnitAt(position, unit) { selectUnits(position, position, unit) }
    // The selection's other end (the cursor when nothing is selected).
    readonly property int anchorPosition: area.selectionStart === area.cursorPosition ? area.selectionEnd : area.selectionStart
    readonly property bool canPaste: area.canPaste
    readonly property string selectedText: area.selectedText
    function selectAll() { area.selectAll() }
    // Ctrl+plus, Ctrl+minus and Ctrl+wheel with the source active: the editor's font size.
    function zoomBy(steps) {
        const size = Workspace.settings.editorFontSize + Math.round(steps)
        Workspace.settings.editorFontSize = Math.max(9, Math.min(32, size))
    }
    // The toolbar: the styles where the cursor (or the selection's start) is, kept up to date
    // shortly after each move or edit, and its commands, which edit the source in one go.
    property var styles: ({})
    function refreshStyles() { binding.requestStyles(Math.min(area.selectionStart, area.cursorPosition)) }
    function format(command) {
        const selection = binding.format(command, area.selectionStart, area.selectionEnd)
        if (selection.start !== undefined)
            area.select(selection.start, selection.end)
        area.forceActiveFocus()
        refreshStyles()
    }
    // Inserts text at the cursor (over the selection), with the cursor `cursor` characters in
    // and Tab's further stops (Snippets.js, in the text), if any.
    function insertAt(text, cursor, stops) {
        const at = area.selectionStart
        binding.replaceRange(at, area.selectionEnd, text)
        area.cursorPosition = at + cursor
        sourceText.setStops(stops, at, text.length)
        area.forceActiveFocus()
    }
    // On a paragraph of its own: a blank line before (unless at a paragraph's start) and after;
    // after the cursor's paragraph or heading, never inside it (BlockPlaces.js).
    function insertBlock(text, cursor, stops) {
        const place = BlockPlaces.place(area.text, area.selectionStart, area.selectionEnd, language.id)
        if (place !== area.selectionStart)
            area.cursorPosition = place
        const t = area.text
        const at = area.selectionStart
        const before = at === 0 || t.substring(at - 2, at) === "\n\n" ? "" : t[at - 1] === "\n" ? "\n" : "\n\n"
        // As many newlines after as make a blank line with what follows (none more).
        const end = area.selectionEnd
        const after = end >= t.length || t.substring(end, end + 2) === "\n\n" ? "" : t[end] === "\n" ? "\n" : "\n\n"
        insertAt(before + text + after, before.length + cursor, Snippets.shifted(stops, before.length))
    }
    function insertReference() {
        if (language.id === "latex") { // \ref{} tied to the word before, the labels offered
            const insert = LatexInserts.filled("\\ref", area.getText(area.selectionStart - 1, area.selectionStart))
            insertAt(insert.text, insert.cursor)
            return Workspace.complete(binding.path, area.cursorPosition, true)
        }
        // At a heading's or list item's start, after its marker ("@== Title" is no heading).
        const lineStart = area.text.lastIndexOf("\n", area.selectionStart - 1) + 1
        const marker = /^(=+|[-+]|\d+\.)[ \t]+/.exec(area.text.substring(lineStart, lineStart + 40))
        if (marker && area.selectionStart === area.selectionEnd && area.selectionStart < lineStart + marker[0].length)
            area.cursorPosition = lineStart + marker[0].length
        // Right after a word, a space first: "see@intro" would read as one word.
        const at = area.selectionStart
        const space = at > 0 && /\w/.test(area.getText(at - 1, at)) ? " " : ""
        // Right before a word, a space after: the label chosen must not run into it.
        const after = /\w/.test(area.getText(area.selectionEnd, area.selectionEnd + 1)) ? " " : ""
        insertAt(space + "@" + after, space.length + 1)
        Workspace.complete(binding.path, area.cursorPosition, true) // the labels to choose from
    }
    function insertFigure(image, width) { // width: a share of the text's, "60%" by default
        if (language.id === "latex") { // graphicx loaded first, in this file's preamble
            const latex = LatexInserts.figure(image, width, Workspace.articleSetup())
            const edit = LatexInserts.preambleEdit(area.text, latex.preamble)
            if (edit)
                binding.replaceRange(edit.at, edit.at, edit.text)
            return insertBlock(latex.text, latex.cursor)
        }
        const figure = "#figure(\n  image(\"" + image + "\", width: " + (width ?? "60%") + "),\n  caption: [],\n)"
        insertBlock(figure, figure.indexOf("caption: [") + "caption: [".length)
    }
    // Reading the styles parses the file: in a long one that is worth doing once typing pauses.
    Timer { id: stylesTimer; interval: area.length > 50000 ? 150 : 40; onTriggered: pane.refreshStyles() }
    function lineOf(position) { return binding.lineColumn(position).line }
    function indexOf(text, from) { return area.text.indexOf(text, from) }
    readonly property bool editorFocused: area.activeFocus
    // Whether the keyboard edits here: the editor has it, or the pages pass it on (from their
    // own window too, where the editor's window is not the active one).
    readonly property bool keysHere: area.activeFocus || side === "page"

    function forceEditorFocus() { area.forceActiveFocus() }
    function showPosition(position) {
        area.cursorPosition = Math.min(position, area.length)
        area.forceActiveFocus()
        const r = area.positionToRectangle(area.cursorPosition)
        flick.contentY = Math.max(0, Math.min(r.y - flick.height / 3, flick.contentHeight - flick.height))
    }
    function showProblems() { problems.open() }
    // A selection made elsewhere (on the pages), from anchor to the cursor at position.
    function selectRange(anchor, position) {
        area.select(anchor, position)
        const r = area.positionToRectangle(position)
        if (r.y < flick.contentY || r.y + r.height > flick.contentY + flick.height)
            flick.contentY = Math.max(0, Math.min(r.y - flick.height / 3, flick.contentHeight - flick.height))
    }
    // Selects from the first occurrence of text to the end of the first occurrence of until
    // after it (or of text), or puts the cursor at text's end (for screenshots).
    function selectText(text, cursorOnly, until) {
        const at = area.text.indexOf(text)
        if (at < 0)
            return
        const stop = until ? area.text.indexOf(until, at) + until.length : at + text.length
        if (cursorOnly)
            area.cursorPosition = stop
        else
            area.select(at, stop)
        area.forceActiveFocus()
    }
    function undo() { area.undo() }
    function redo() { area.redo() }
    function cut() { area.cut() }
    function copy() { area.copy() }
    function paste() { area.paste() }

    TypstEditor {
        id: binding
        document: area.textDocument
        onPathChanged: { pane.reportCursor(); pane.sourceText.setStops(null) }
        onStylesFound: found => pane.styles = found
    }

    // A key while the completions are open: true when the list took it. Keys typed faster than
    // the app takes them come in one go, so what was typed since is looked at first: "(" then
    // Enter is a new line after "figure(", not the completion over it.
    function completionKey(key) {
        followCompletions()
        if (!completions.visible)
            return false
        if (key === Qt.Key_Down)
            completions.move(1)
        else if (key === Qt.Key_Up)
            completions.move(-1)
        else if (key === Qt.Key_Return || key === Qt.Key_Tab)
            completions.apply()
        else if (key === Qt.Key_Escape)
            completions.close()
        else
            return false
        return true
    }
    // Open completions after an edit or a move (once both the text and the cursor have changed):
    // a name typed on from where they apply narrows them; anything else closes them.
    function followCompletions() {
        if (!completions.visible || area.cursorPosition === completions.askedAt)
            return
        const typed = area.cursorPosition >= completions.from
                      ? area.getText(completions.from, area.cursorPosition) : null
        // A name goes on while it is a name; in a string (a font, a path), up to its end.
        const inString = area.getText(completions.from, completions.from + 1) === "\""
                         || completions.from > 0 && area.getText(completions.from - 1, completions.from) === "\""
        const goesOn = CompletionTriggers.goesOn(typed, inString, "@{,".indexOf(area.getText(completions.from - 1, completions.from)) >= 0)
        if (goesOn && completions.narrow(typed))
            completions.askedAt = area.cursorPosition
        else
            completions.close()
    }

    // The cursor and the selection's other end, for the preview and the session.
    function reportCursor() {
        Workspace.carets.setCursor(binding.path, area.cursorPosition,
                                   area.selectionStart === area.cursorPosition ? area.selectionEnd : area.selectionStart)
    }

    Connections {
        target: Workspace
        function onCompletionsReady(path, position, from, items) {
            // Typing may have gone on while Typst looked (#out typed fast after #): still a name
            // (or a string's text), the completions are for it, narrowed.
            const cursor = area.cursorPosition
            if (path !== binding.path || cursor < position)
                return
            const since = area.getText(position, cursor)
            if (cursor > position && !/^[A-Za-z0-9_.:\-\u00C0-\uFFFF ]*$/.test(since))
                return
            const shown = completions.matching(items, area.getText(from, cursor))
            if (shown.length === 0)
                return
            completions.from = from
            completions.allItems = items
            completions.items = shown
            completions.askedAt = cursor
            completions.open()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        ConflictBanner {
            Layout.fillWidth: true
            visible: binding.conflicts.length > 0
            conflicts: binding.conflicts
            onNextRequested: {
                pane.nextConflict = (pane.nextConflict + 1) % binding.conflicts.length
                pane.showPosition(binding.conflicts[pane.nextConflict].start)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            EditorGutter {
                id: gutter
                Layout.fillHeight: true
                Layout.preferredWidth: 26 + Math.max(2, String(area.lineCount).length) * fontMetrics.averageCharacterWidth
                document: area.textDocument
                contentY: flick.contentY
                textTop: area.topPadding
                font: area.font
                currentLine: binding.lineColumn(area.cursorPosition).line
                lineColors: Workspace.settings.authorMargin ? binding.lineColors.map(i => i >= 0 ? Theme.personColor(i) : "") : []
                errorLines: errorMarks.errorLines
                warningLines: errorMarks.warningLines
                FontMetrics { id: fontMetrics; font: area.font }
                // Over a line's mark (or number): its errors' card.
                HoverHandler {
                    onPointChanged: errorMarks.gutterLine = errorMarks.lineAt(point.position.y + flick.contentY)
                    onHoveredChanged: if (!hovered) errorMarks.gutterLine = -1
                }
            }

            ScrollView {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                TextArea {
                    id: area
                    enabled: binding.path !== ""
                    readOnly: !binding.hasText
                    font.family: Theme.monoFont
                    font.pixelSize: Workspace.settings.editorFontSize
                    font.features: Theme.codeFeatures
                    color: Theme.ink
                    selectionColor: Theme.accentBg
                    selectedTextColor: Theme.ink
                    selectByMouse: true
                    persistentSelection: true
                    wrapMode: Workspace.settings.wrapLines ? TextEdit.Wrap : TextEdit.NoWrap
                    // Wrapping again after not: back to the view's width (the width grown for the
                    // longest line would stay).
                    width: Workspace.settings.wrapLines ? scroll.availableWidth : Math.max(implicitWidth, scroll.availableWidth)
                    tabStopDistance: 4 * fontMetrics.averageCharacterWidth
                    leftPadding: 8
                    rightPadding: 16
                    topPadding: 12
                    // None at the bottom: in a scroll view the text area does not draw its text within
                    // its paddings of the view (Qt clips to the view less them), so a bottom
                    // padding left the lines at the foot of the view blank.
                    bottomPadding: 0
                    background: null
                    placeholderText: binding.path === "" ? "Choose a file on the left." : ""
                    placeholderTextColor: Theme.faint

                    Keys.onReleased: event => { if (event.key === Qt.Key_Control) nav.hover(null, false) }
                    Keys.onPressed: event => {
                        pane.arrived = false
                        pane.sourceText.typedOverMarker(event)
                        if (event.key === Qt.Key_Control)
                            nav.hover(null, true)
                        if (event.key === Qt.Key_F12) {
                            nav.goFromCursor()
                            event.accepted = true
                            return
                        }
                        if (event.key === Qt.Key_F8 && nav.references.step((event.modifiers & Qt.ShiftModifier) ? -1 : 1)) {
                            event.accepted = true
                            return
                        }
                        if (completions.visible) {
                            event.accepted = pane.completionKey(event.key) || pane.sourceText.bracketKey(event, pane.side)
                        } else if (event.key === Qt.Key_Escape && params.opened) {
                            params.dismiss()
                            event.accepted = true
                        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                   && (event.modifiers & Qt.ControlModifier)) {
                            pane.toggleSideRequested()
                            event.accepted = true
                        } else if ((event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) && pane.side === "page"
                                   && pane.pageKeys.tableStep(event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1)) {
                            event.accepted = true
                        } else if (pane.side === "page" && area.selectionStart === area.selectionEnd && pane.pageKeys.key(event)) {
                            event.accepted = true
                        } else if (pane.sourceText.editKey(event, pane.side, pane.styles.mode === "markup")) {
                            event.accepted = true
                        } else if (pane.moveKey(event)) {
                            event.accepted = true
                        } else if (event.key === Qt.Key_Space && (event.modifiers & Qt.ControlModifier)) {
                            if (pane.side !== "source" || pane.sourceText.inString() || !params.toggle()) // in a call: its parameters, but in its string (a font, a path) completions
                                Workspace.complete(binding.path, cursorPosition, true)
                            event.accepted = true
                        }
                    }
                    // Ctrl+click: to a definition when on one (underlined), else to the pages.
                    onPressed: event => {
                        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
                        if (!(ctrl && nav.clicked(event.x, event.y)))
                            pane.sideRequested(ctrl ? "page" : "source")
                    }
                    // The cursor blinks only while this is the active side.
                    cursorDelegate: Item {
                        width: 2
                        visible: pane.side === "page" || area.activeFocus
                        Rectangle {
                            id: bar
                            width: 2
                            height: parent.height
                            color: Theme.ink
                            opacity: pane.side === "source" ? 1 : 0.4
                            SequentialAnimation on visible {
                                id: blink
                                running: pane.side === "source" && area.activeFocus
                                loops: Animation.Infinite
                                PropertyAction { value: true }
                                PauseAnimation { duration: 530 }
                                PropertyAction { value: false }
                                PauseAnimation { duration: 530 }
                                onRunningChanged: if (!running) bar.visible = true
                            }
                            Connections {
                                target: area
                                function onCursorPositionChanged() { if (blink.running) blink.restart() }
                            }
                        }
                        // My name, for a moment after the active side changes.
                        Rectangle {
                            visible: pane.nameShown
                            x: -1
                            y: -height + 1
                            width: myName.implicitWidth + 8
                            height: myName.implicitHeight + 2
                            radius: 3
                            color: Theme.personColor(Workspace.session.myColor)
                            UiText {
                                id: myName
                                anchors.centerIn: parent
                                text: Workspace.settings.shownName
                                color: "white"
                                font.pixelSize: Theme.caption
                            }
                        }
                    }
                    onCursorPositionChanged: {
                        if (pane.side === "source")
                            pane.arrived = false
                        pane.reportCursor()
                        stylesTimer.restart()
                        Qt.callLater(pane.followCompletions)
                    }
                    onSelectionStartChanged: pane.reportCursor()
                    onSelectionEndChanged: pane.reportCursor()
                    onTextChanged: {
                        pane.contentChanged()
                        stylesTimer.restart()
                        if (pane.keysHere)
                            typingPause.restart()
                    }
                    // Typing a name (not the colouring's formatting passes, which also count as
                    // text changes) narrows completions; anything else closes them, and a "#" or
                    // a reference's "@" asks for them (CompletionTriggers). The length can change
                    // a little after an edit made here (a toolbar insert asking for completions):
                    // that keeps them while the cursor is where they were asked for.
                    onLengthChanged: {
                        Qt.callLater(pane.followCompletions)
                        // Asked once the edit has reached the compiler (it hears of it next).
                        const asked = pane.keysHere ? CompletionTriggers.asked(getText(Math.max(0, cursorPosition - 2), cursorPosition), pane.styles.mode, pane.language.completionTriggers) : ""
                        const at = cursorPosition - (asked === "{}" ? 1 : 0)
                        if (asked !== "")
                            Qt.callLater(() => Workspace.complete(binding.path, at, asked === "@"))
                    }

                    RemoteCursors { anchors.fill: parent; editor: area; path: binding.path }
                    BracketMatch { anchors.fill: parent; area: area; active: pane.side === "source" }
                    SourceSpelling { id: spellMarks; anchors.fill: parent; area: area; path: binding.path; flick: pane.flick; onDictionaryMissing: message => toast.show(message)
                                     onNoneMisspelt: toast.show(spellMarks.on ? "No misspelt words in this file" : "Spelling is not checked (Settings, or no dictionary)") }
                    SourceErrors {
                        id: errorMarks
                        anchors.fill: parent
                        area: area
                        view: pane.flick
                        path: binding.path
                        active: pane.side === "source" && area.activeFocus
                        mouse: nav.mouse
                        quiet: pane.cardsQuiet
                        completionsOpen: completions.visible
                    }
                    SourceEdits {
                        id: editMarks
                        anchors.fill: parent
                        area: area
                        path: binding.path
                        active: pane.side === "source" && area.activeFocus && !completions.visible
                    }
                    SourceNavigation {
                        id: nav
                        anchors.fill: parent
                        area: area
                        source: binding
                        active: pane.side === "source" && area.activeFocus
                        completionsOpen: completions.visible
                        onDefinitionChosen: definition => pane.definitionChosen(definition)
                        onReferenceChosen: (path, position) => pane.referenceChosen(path, position)
                        onNotFound: what => pane.showToast(what)
                    }
                    // The right button: the edit menu (Cut, Copy, Paste, Select all), with
                    // corrections first on a misspelt word.
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: point => editMenu.openAt(area, point.position.x, point.position.y,
                                                           spellMarks.wordAt(area.positionAt(point.position.x, point.position.y)))
                    }
                    // Scrolling: four lines a notch (Qt's own step is slow in a long text), a
                    // touchpad's movement as it is, both times Settings → Editor → Scrolling speed.
                    // A WheelHandler takes only a mouse's events unless told: under Wayland a
                    // laptop's wheel can come as the touchpad's device, and then the ScrollView
                    // scrolled at Qt's own pace.
                    WheelHandler {
                        objectName: "sourceWheel"
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        acceptedModifiers: Qt.NoModifier
                        onWheel: event => {
                            const gesture = event.phase !== Qt.NoScrollPhase
                            const delta = Wheel.pixels(event.angleDelta.y, event.pixelDelta.y, gesture,
                                                       fontMetrics.height, Workspace.settings.scrollSpeed)
                            pane.wheelScroll(delta, Workspace.settings.smoothScrolling && !gesture)
                        }
                    }
                    // Settings → Editor → Smooth scrolling: a notch glides to its place. Notches
                    // during a glide add to where it is going; a touchpad already moves smoothly.
                    NumberAnimation {
                        id: glide
                        target: pane.flick
                        property: "contentY"
                        duration: 150
                        easing.type: Easing.OutCubic
                    }
                    // Fine-grained wheels and touchpads send parts of a notch: they add up to steps.
                    WheelHandler {
                        property real pending: 0
                        objectName: "zoomWheel"
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        acceptedModifiers: Qt.ControlModifier
                        onWheel: event => {
                            pending += event.angleDelta.y / 120
                            const steps = Math.trunc(pending)
                            if (steps !== 0) {
                                pending -= steps
                                pane.zoomBy(steps)
                            }
                        }
                    }

                    Repeater {
                        model: binding.conflicts
                        delegate: ConflictCard {
                            editor: area
                            onResolve: (index, choice) => binding.resolveConflict(index, choice)
                        }
                    }
                }
            }
        }

        StatusStrip {
            Layout.fillWidth: true
            // The length read too: another file's text in (a new file's, say) updates it even
            // when the cursor's number stays the same.
            position: binding.lineColumn(Math.min(area.cursorPosition, area.length))
            pagesActive: pane.side === "page"
            onProblemsRequested: problems.open()
            onErrorChosen: (path, position) => problems.chosen(path, position) // as from the list
        }
    }
    readonly property Flickable flick: scroll.contentItem as Flickable
    // Find in the file, and replace (Ctrl+F, Ctrl+H), over the text's top right corner.
    readonly property FindBar findBar: FindBar { editor: pane }
    // Each file's cursor and scroll, for going back to it.
    readonly property FilePlaces places: FilePlaces { area: area; flick: pane.flick; path: binding.path; source: binding }

    // A word along the bottom after a jump (where it came from, how to go back) or a command.
    Toast {
        id: toast
        objectName: "toast"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40
    }

    Problems {
        id: problems
        x: 8
        y: pane.height - height - 34
        width: Math.min(560, pane.width - 16)
        onChosen: (path, position) => window.openFile(path, position)
    }

    EditContextMenu { id: editMenu; editor: pane }
    readonly property alias contextMenu: editMenu // for the app's tests
    readonly property alias spelling: spellMarks // its misspelt words, marked on the pages too
    readonly property alias completionPopup: completions
    readonly property alias paramCard: params
    readonly property alias problemsPopup: problems
    readonly property alias aiEditMarks: editMarks

    // While the pages are the side typed in, completions go in their dock (completionsDock).
    property Item completionsDock: null
    readonly property bool completionsDocked: side === "page" && completionsDock !== null
    CompletionPopup {
        id: completions
        parent: pane.completionsDocked ? pane.completionsDock : pane
        x: pane.completionsDocked ? 0 : area.cursorRectangle.x + area.leftPadding + gutter.width
        // Under the cursor's line; above it when there is no room below (the line at the foot).
        readonly property real lineTop: area.cursorRectangle.y + area.topPadding - flick.contentY
                                        + (binding.conflicts.length > 0 ? 36 : 0)
        readonly property real below: lineTop + area.cursorRectangle.height
        y: pane.completionsDocked ? 0 : below + height <= pane.height - 8 ? below : Math.max(4, lineTop - height)
        width: pane.completionsDocked ? pane.completionsDock.width : 380
        maxHeight: pane.completionsDocked ? 166 : 264
        onApplied: (from, apply) => {
            // A string's completion comes with its quotes: those already there are replaced.
            let start = from
            let end = area.cursorPosition
            if (apply.startsWith("\"") && start > 0 && area.getText(start - 1, start) === "\"")
                --start
            if (apply.endsWith("\"") && apply.length > 1 && area.getText(end, end + 1) === "\"")
                ++end
            area.cursorPosition = binding.applyCompletion(start, end, apply)
        }
    }
    // Ctrl+Space in a call's parentheses: its parameters beside the line, else under it (ParamPlace).
    ParamCard {
        id: params
        area: area
        source: binding
        active: pane.side === "source" && !pane.arrived && area.activeFocus && !completions.visible && !nav.references.opened
                && errorMarks.shown.length === 0 && editMarks.current === undefined
        readonly property var at: ParamPlace.place(area, { width: 440, height: height, narrowest: 300 }, { x: gutter.width + area.leftPadding,
            y: area.topPadding - flick.contentY + (binding.conflicts.length > 0 ? 36 : 0) }, { width: pane.width, height: pane.height })
        x: at.x
        y: at.y
        width: at.width
    }
}
