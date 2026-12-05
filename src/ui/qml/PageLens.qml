import QtQuick
import Typstuff

// The source lens's place and its bond with the editor. While the cursor is active on the pages
// and inside an equation, the lens opens under it showing the equation's source between its
// dollars (which stay: emptied, it leaves `$$`; Backspace in it then takes the formula away);
// typing there edits the source, moving there moves the cursor. The arrows reaching an equation
// do not open it (it would take room for nothing): a click on the equation or Enter does.
// Display math opens a gap in the page for it (the delegates read gapPage, cutPt and gap);
// inline math floats over the lines below.
Item {
    id: controller
    required property ListView list
    required property var editor // EditorPane
    property bool active: false // the cursor is active on the pages
    // In the dock: the equation's source goes there (the page opens no gap), while it is the
    // tool shown.
    property Item dock: null
    property bool shown: true
    // The keys' motion on the pages: an equation it moves into stays shut.
    property var motion: null

    signal toggleSide()
    // Up or Down out of the lens: the cursor goes on a line of the pages up or down.
    signal verticalLeave(int direction, bool select)
    // Where the cursor was when it left the lens by Up or Down, or where the arrows took it, so
    // that the lens does not open there (until a click or Enter asks for it).
    property int leftAt: -1
    property alias lensItem: view

    property bool isOpen: false
    property string path: ""
    property int start: 0
    property int end: 0
    property bool block: false
    property int page: -1
    property real cutPt: 0   // where the lens goes on its page, in points from the top
    property real notchPt: 0 // the cursor's x on the page, in points
    property bool applying: false
    // Its delimiters as the source has them: Typst's $ and $, LaTeX's \[ and \], $$, or
    // \begin{equation} and \end{equation}; the field holds what is between them.
    property string opener: "$"
    property string closer: "$"
    // Display math's label (and where one goes), for the lens's label field.
    property var labelled: null
    function findLabel() {
        const found = block ? editor.source.inspect(start + opener.length).labelled : null
        labelled = found && found.kind === "equation" ? found : null
    }
    readonly property int gapPage: isOpen && block && !dock ? page : -1
    readonly property real gap: view.implicitHeight + 10
    readonly property var error: {
        if (!isOpen)
            return null
        for (const d of Workspace.diagnostics)
            if (d.error && d.path === path && d.start < end && d.end > start)
                return d
        return null
    }
    // The equation's areas on its page, faded while it has an error.
    property var areas: []
    readonly property var fadedAreas: error ? areas : []
    // While the latest compile failed, the pages are an older text's: places found in them for
    // today's positions would be off, so the lens stays put and my cursor there hides.
    readonly property bool stale: Workspace.errorCount > 0

    // Closes the lens; the keyboard goes back to the editor if the lens had it (or if asked).
    function close(refocus) {
        if (!isOpen)
            return
        isOpen = false
        if (refocus || view.hasFocus)
            editor.forceEditorFocus()
    }

    // Opens, follows or closes the lens after the cursor, the pages or the side changed.
    function consider() {
        if (applying)
            return
        const cursor = editor.cursorPosition
        if (!active || Workspace.previewing !== "") {
            close(false)
            return
        }
        if (isOpen) {
            if (editor.path !== path || cursor < start || cursor > end)
                close(false)
            else {
                place()
                if (!view.hasFocus)
                    view.focusAt(cursor - start - opener.length)
            }
            return
        }
        if (motion && motion.moving)
            leftAt = cursor
        if (cursor !== leftAt)
            leftAt = -1
        // Not while selecting: a selection goes through equations as through text.
        if (editor.hasSelection || cursor === leftAt)
            return
        const found = Workspace.carets.equationAt(editor.path, cursor)
        // The last compile may be a keystroke behind the editor: open only on a real equation,
        // its delimiters where they were ($ or a command's backslash, then $ or a bracket).
        if (found.start === undefined || found.innerStart <= found.start || found.end <= found.innerEnd)
            return
        const opens = editor.textRange(found.start, found.innerStart)
        const closes = editor.textRange(found.innerEnd, found.end)
        if (!/^[$\\]/.test(opens) || !/[$\])}]$/.test(closes))
            return
        path = editor.path
        start = found.start
        end = found.end
        block = found.block
        opener = opens
        closer = closes
        view.load(editor.textRange(found.innerStart, found.innerEnd), cursor - found.innerStart)
        isOpen = true
        findLabel()
        place()
    }

    // Under the equation (display math) or under the cursor's line (inline).
    function place() {
        if (stale && page >= 0)
            return
        const mine = Workspace.carets.carets.find(c => c.mine)
        const all = Workspace.carets.areasOf(path, start, end)
        const onPage = all.filter(a => a.page === (mine ? mine.page : all[0]?.page))
        if (!mine && onPage.length === 0)
            return
        page = mine ? mine.page : onPage[0].page
        controller.areas = onPage
        notchPt = mine ? mine.x : onPage[0].x
        cutPt = block && onPage.length > 0 ? Math.max(...onPage.map(a => a.y + a.height))
                                           : (mine ? mine.top + mine.height : onPage[0].y + onPage[0].height)
    }

    // Opening on request: a click on the pages (on the equation, or the same place again), Enter.
    function openHere() {
        leftAt = -1
        Qt.callLater(consider)
    }
    onActiveChanged: consider()
    Connections {
        target: Workspace
        function onClickedTo() { controller.openHere() }
    }
    Connections {
        target: controller.editor.pageKeys
        function onEquationWanted() { controller.openHere() }
    }
    Connections {
        target: controller.editor
        function onCursorPositionChanged() { controller.consider() }
        function onPathChanged() { controller.consider() }
        // An edit made elsewhere (someone else's): show the equation as it is now, from its
        // opener to the next closer.
        function onContentChanged() {
            if (!controller.isOpen || controller.applying)
                return
            const editor = controller.editor
            const opener = controller.opener
            const closer = controller.closer
            if (editor.textRange(controller.start + opener.length, controller.end - closer.length) === view.text
                    && editor.textRange(controller.end - closer.length, controller.end) === closer) {
                controller.findLabel()
                return
            }
            const closing = editor.indexOf(closer, controller.start + opener.length)
            if (editor.textRange(controller.start, controller.start + opener.length) !== opener || closing < 0) {
                controller.close(false)
                return
            }
            controller.end = closing + closer.length
            view.load(editor.textRange(controller.start + opener.length, closing),
                      editor.cursorPosition - controller.start - opener.length)
        }
        // The lens keeps the keyboard while it is open (a click on the page focuses the editor).
        function onEditorFocusedChanged() {
            if (controller.isOpen && controller.editor.editorFocused)
                Qt.callLater(() => { if (controller.isOpen) view.focusAt(controller.editor.cursorPosition - view.inner) })
        }
    }
    Connections {
        target: Workspace.carets
        function onCaretsChanged() { controller.consider() }
    }

    // The lens, in the list's content so that it scrolls with the pages.
    readonly property Item pageItem: isOpen && page >= 0 ? list.itemAtIndex(page) : null
    SourceLens {
        id: view
        parent: controller.dock ? controller.dock : controller.list.contentItem
        z: 10
        visible: controller.isOpen && (controller.dock ? controller.shown : controller.pageItem !== null)
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        readonly property real pageScale: controller.pageItem ? controller.pageItem.pageScale : 1 // qmllint disable missing-property
        readonly property real sheetX: controller.pageItem ? controller.pageItem.sheetItem.x : 0 // qmllint disable missing-property
        readonly property real sheetWidth: controller.pageItem ? controller.pageItem.sheetItem.width : 400 // qmllint disable missing-property
        width: controller.dock ? controller.dock.width : Math.min(sheetWidth - 16, Math.max(320, sheetWidth * 0.84))
        x: controller.dock ? 0 : (controller.pageItem ? controller.pageItem.x : 0) + sheetX + (sheetWidth - width) / 2
        y: controller.dock ? 0 : (controller.pageItem ? controller.pageItem.y : 0) + 1 + controller.cutPt * pageScale + 2
        notchX: controller.dock ? -100 : sheetX + controller.notchPt * pageScale - (x - (controller.pageItem ? controller.pageItem.x : 0))
        line: controller.editor.lineOf(controller.start)
        file: controller.path
        error: controller.error ? controller.error.message : ""
        editor: controller.editor
        labelled: controller.labelled
        inline: !controller.block

        // The field holds what is between the delimiters: inner is where that starts in the
        // source, innerEnd where it ends.
        readonly property int inner: controller.start + controller.opener.length
        readonly property int innerEnd: controller.end - controller.closer.length
        onEdited: (text, cursor) => {
            if (!controller.isOpen || text === controller.editor.textRange(view.inner, view.innerEnd))
                return
            controller.applying = true
            // Only what changed, so that letters typed one after another are one step to undo,
            // as in the source (the whole equation each time was a step per letter).
            const old = controller.editor.textRange(view.inner, view.innerEnd)
            let same = 0
            while (same < old.length && same < text.length && old[same] === text[same])
                ++same
            let tail = 0
            while (tail < old.length - same && tail < text.length - same
                   && old[old.length - 1 - tail] === text[text.length - 1 - tail])
                ++tail
            controller.editor.replaceRange(view.inner + same, view.innerEnd - tail,
                                           text.slice(same, text.length - tail))
            controller.end = view.inner + text.length + controller.closer.length
            controller.editor.setCursor(view.inner + cursor)
            controller.applying = false
        }
        onSelectionMoved: (anchor, cursor) => {
            if (!controller.isOpen)
                return
            controller.applying = true
            if (anchor === cursor)
                controller.editor.setCursor(view.inner + cursor)
            else
                controller.editor.select(view.inner + anchor, view.inner + cursor)
            controller.applying = false
        }
        onLeave: (where, select) => {
            const editor = controller.editor
            controller.applying = true
            if (where === "remove") { // Backspace in the emptied field: the formula goes
                editor.replaceRange(controller.start, controller.end, "")
                editor.setCursor(controller.start)
                controller.close(true)
                controller.applying = false
            } else if (where === "toggle") {
                controller.close(true)
                controller.applying = false
                controller.toggleSide()
            } else if (where === "up" || where === "down") {
                // From where the cursor is in the equation, on to the pages' next line.
                controller.leftAt = editor.cursorPosition
                controller.close(true)
                controller.applying = false
                controller.verticalLeave(where === "down" ? 1 : -1, select)
            } else {
                // The cursor leaves the equation first, so that nothing reopens the lens on it.
                const at = where === "start" || where === "lineStart" ? controller.start : controller.end
                if (select)
                    editor.select(view.inner + view.anchor, at)
                else
                    editor.setCursor(at)
                controller.close(true)
                controller.applying = false
                // Home or End in inline math: on to the pages' line's start or end.
                if (where === "lineStart" || where === "lineEnd")
                    editor.lineEdge(where === "lineEnd" ? 1 : -1, select)
            }
        }
    }
}
