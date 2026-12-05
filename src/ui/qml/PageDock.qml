pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff
import "ErrorHelp.js" as ErrorHelp
import "Cards.js" as Cards

// Along the bottom of the pages: what the cursor is in, as a path of what holds it (its section,
// the calls around it, a reference, an equation, an error), and the tool for one of them, so
// that nothing covers the pages. By default the innermost one with a tool; a step clicked (or
// Alt+Shift+Up / Alt+Shift+Down) is shown instead while the cursor stays in it; a step double-clicked
// selects all of its text. On the right, the page counter (one page at a time; a deck's slide
// and step) and the zoom.
Rectangle {
    id: dock
    required property var preview // PreviewPane
    required property var editor  // EditorPane
    required property var lens    // PageLens
    property bool active: false   // the cursor is active on the pages
    property bool folded: false
    property var chosen: null     // the step picked: {kind, start, end}
    readonly property alias toolArea: area
    // The deck's slides on the pages: the counter's, the steps' markers and Ctrl+PgDown's.
    readonly property SlideMap slideMap: SlideMap { editor: dock.editor; preview: dock.preview }
    readonly property SlideFollow slideFollow: SlideFollow { editor: dock.editor; preview: dock.preview; slides: dock.slideMap }

    color: Theme.surface
    // Its height: what the tool shown needs. It grows at once, but shrinks only once the cursor
    // rests (or the tool is folded), so that moving along text past links and references does
    // not make the pages above it bounce.
    readonly property real wantedHeight: header.height + (folded || showing === "" || toolHeight <= 0 ? 0 : Math.min(toolHeight + 16, maxToolHeight))
    property real heldHeight: 0
    implicitHeight: heldHeight
    Behavior on implicitHeight { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    // While the source is active the dock keeps its height (its tool gone), so that switching
    // sides does not resize the pages; back on the pages it follows the tool again.
    function hold() {
        if (!active)
            return
        if (wantedHeight >= heldHeight) {
            shrink.stop()
            heldHeight = wantedHeight
        } else {
            shrink.restart()
        }
    }
    onWantedHeightChanged: hold()
    onFoldedChanged: { shrink.stop(); heldHeight = wantedHeight }
    Component.onCompleted: heldHeight = wantedHeight
    Timer { id: shrink; interval: 450; onTriggered: dock.heldHeight = dock.wantedHeight }
    readonly property real maxToolHeight: preview.height * 0.4
    // Edit → Go to on the pages: the page (the slide) to go to typed under them, as Ctrl+G.
    function typePage() { zoomBar.typePage() }
    // The bar along the bottom (the path, the page arrows, the zoom), which always shows.
    readonly property real barHeight: header.height

    // What the cursor is in, asked of the text as it is now (the calls around it, innermost
    // first, and a reference); kept apart from the cards', which follow the step shown.
    property var found: ({})
    function inspect() { found = active && editor && editor.path !== "" ? editor.source.inspect(editor.cursorPosition) : {} }
    onActiveChanged: { inspect(); hold() }

    // The path to the cursor, outermost first: [{kind, label, start, end, call}].
    readonly property var crumbs: {
        if (!active || !editor || editor.path === "")
            return []
        const out = []
        const cursor = editor.cursorPosition
        const sections = Workspace.outline.filter(e => e.kind === "heading" && e.path === editor.path && e.position <= cursor)
        if (sections.length > 0) {
            const s = sections[sections.length - 1]
            out.push({ kind: "section", label: s.text, start: s.position, end: s.position })
        }
        const calls = found.calls || []
        for (let i = calls.length - 1; i >= 0; --i) {
            const c = calls[i]
            out.push({ kind: kindOf(c.name, c), label: labelOf(c.name), start: c.range.start, end: c.range.end, call: i })
        }
        const ref = found.reference || null
        if (ref && latex)
            out.push({ kind: "card", label: "\\" + ref.form + "{" + ref.name + "}", start: ref.range.start, end: ref.range.end, call: -1 })
        else if (ref)
            out.push({ kind: "card", label: "@" + ref.name, start: ref.range.start, end: ref.range.end, call: -1 })
        if (lens.isOpen)
            out.push({ kind: "math", label: "Equation", start: lens.start, end: lens.end })
        const error = errorAtCursor
        if (error && editor.cardsQuiet) // not while typing: the error may be the half-typed word
            out.push({ kind: "error", label: "Error", start: error.start, end: Math.max(error.end, error.start) })
        if (editor.completionsDocked && editor.completionsOpen)
            out.push({ kind: "completions", label: "Completions", start: cursor, end: cursor })
        return out
    }
    // LaTeX's commands and environments mostly have no cards (Cards.latexCard): their crumbs
    // only say where the cursor is, as a section's does; its links open the link card.
    readonly property bool latex: editor ? editor.language.id === "latex" : false
    function kindOf(name, call) {
        if (name === "link" || name === "\\href" || name === "\\url" || name === "\\hyperref")
            return "link"
        return !latex || Cards.cardForCall(name, "latex", call) !== "" ? "card" : "section"
    }
    function labelOf(name) {
        const known = { "figure": "Figure", "table": "Table", "table.cell": "Cell", "image": "Image",
                        "footnote": "Footnote", "link": "Link", "ai": "AI question", "ai-conversation": "AI conversation",
                        "cite": "Citation", "ref": "Reference", "heading": "Heading", "block": "Block", "box": "Box",
                        "text": "Text", "emph": "Emphasis", "strong": "Strong", "underline": "Underline",
                        "strike": "Strikethrough", "highlight": "Highlight", "smallcaps": "Small caps",
                        "sub": "Subscript", "super": "Superscript", "raw": "Code", "quote": "Quote",
                        "align": "Align", "pad": "Padding", "grid": "Grid", "grid.cell": "Cell", "stack": "Stack",
                        "columns": "Columns", "place": "Placed", "rect": "Rectangle", "circle": "Circle",
                        "list": "List", "enum": "Numbered list", "terms": "Terms", "par": "Paragraph",
                        "outline": "Outline", "bibliography": "Bibliography", "math.equation": "Equation",
                        "\\ai": "AI question", "\\aiconversation": "AI conversation", "\\href": "Link", "\\url": "Link", "\\hyperref": "Link", "\\footnote": "Footnote",
                        "\\emph": "Emphasis", "\\textbf": "Bold", "\\textit": "Italic", "\\caption": "Caption",
                        "itemize": "List", "enumerate": "Numbered list", "description": "Terms", "tabular": "Table",
                        "equation": "Equation", "align": "Equation", "frame": "Slide", "theorem": "Theorem",
                        "lemma": "Lemma", "proof": "Proof" }
        return known[name] || (latex ? name : "#" + name)
    }
    readonly property var errorAtCursor: {
        if (!editor)
            return null
        const cursor = editor.cursorPosition
        return Workspace.diagnostics.find(d => d.path === editor.path && d.start <= cursor && cursor <= Math.max(d.end, d.start)) || null
    }

    // The step shown: completions while they are open; the one picked while the cursor is in
    // it; else the innermost (the section alone has no tool: then none shows). In LaTeX, where
    // most commands and environments have no card, the innermost that has one (a frame's, for
    // the \item the cursor is on).
    readonly property int current: {
        const n = crumbs.length
        const listing = crumbs.findIndex(c => c.kind === "completions")
        if (listing >= 0)
            return listing
        if (chosen)
            for (let i = 0; i < n; ++i)
                if (crumbs[i].kind === chosen.kind && crumbs[i].start === chosen.start && crumbs[i].end === chosen.end)
                    return i
        for (let i = n - 1; latex && i >= 0; --i)
            if (crumbs[i].kind !== "section")
                return i
        return n - 1
    }
    readonly property var shownCrumb: current >= 0 ? crumbs[current] : null
    // Which tool is in the dock: "card", "math", "link", "error", "completions", or "" for none.
    readonly property string showing: !shownCrumb ? "" : shownCrumb.kind === "section" ? "" : shownCrumb.kind
    // Which call the cards show (an index into the inspection's calls; -1 for a reference).
    readonly property int cardCall: shownCrumb && shownCrumb.kind === "card" ? shownCrumb.call : 0
    readonly property real toolHeight: showing === "error" ? errorTool.implicitHeight
                                       : showing === "completions" ? editor.completionsHeight
                                       : area.shownHeight

    // A tap picks the step; a second one soon after on the same step selects its text. Counted
    // here, not by the tap handler: the first tap can rebuild the steps under the second.
    property var lastTap: null
    function tapped(index) {
        const c = crumbs[index]
        const now = Date.now()
        const again = lastTap && c && lastTap.start === c.start && lastTap.end === c.end && now - lastTap.time < 400
        lastTap = again || !c ? null : { start: c.start, end: c.end, time: now }
        folded = false
        pick(index)
        if (again && c.end > c.start)
            editor.select(c.start, c.end)
    }
    function pick(index) {
        const c = crumbs[index]
        chosen = c ? { kind: c.kind, start: c.start, end: c.end } : null
    }
    // Alt+Shift+Up (-1, outwards) and Alt+Shift+Down (1, inwards): the step next to the one shown.
    function step(direction) {
        const target = current + direction
        if (target >= 0 && target < crumbs.length && crumbs[target].kind !== "section")
            pick(target)
    }
    // A choice holds while the cursor is in what it names.
    Connections {
        target: dock.editor
        function onCursorPositionChanged() {
            const c = dock.chosen
            const at = dock.editor.cursorPosition
            if (c && (at < c.start || at > c.end))
                dock.chosen = null
            dock.inspect()
        }
        function onContentChanged() { Qt.callLater(dock.inspect) }
        function onPathChanged() { dock.chosen = null; dock.inspect() }
    }

    Hairline { anchors.top: parent.top; width: parent.width }
    // At the bottom, where it stays as the dock grows: the tools open above it, so the page
    // arrows and the zoom do not move from under the mouse.
    RowLayout {
        id: header
        anchors.bottom: parent.bottom
        width: parent.width
        height: 34
        spacing: 4
        // The path: as much as fits, the innermost steps always (the start fades out instead).
        Item {
            id: strip
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 4
            clip: true
            Row {
                id: path
                objectName: "dockPath"
                x: Math.min(0, strip.width - width)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                Repeater {
                    model: dock.crumbs
                    delegate: Row {
                        id: crumb
                        required property var modelData
                        required property int index
                        readonly property bool isCurrent: index === dock.current
                        readonly property bool isSection: modelData.kind === "section"
                        spacing: 1
                        UiText {
                            visible: crumb.index > 0
                            text: "›"
                            color: Theme.faint
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Rectangle {
                            objectName: "crumb:" + crumb.modelData.label
                            width: label.width + 12
                            height: 22
                            radius: Theme.rowRadius
                            color: crumb.isCurrent && !crumb.isSection ? Theme.neutral : hover.hovered ? Theme.hover : "transparent"
                            UiText {
                                id: label
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, crumb.isSection ? 160 : 130)
                                text: crumb.modelData.label
                                elide: Text.ElideRight
                                font.pixelSize: Theme.small
                                font.weight: crumb.isCurrent && !crumb.isSection ? Font.Medium : Font.Normal
                                color: crumb.modelData.kind === "error" ? Theme.dangerText
                                     : crumb.isCurrent && !crumb.isSection ? Theme.ink : Theme.muted
                            }
                            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: dock.tapped(crumb.index) }
                            ToolTip.visible: hover.hovered && label.truncated
                            ToolTip.text: crumb.modelData.label
                            ToolTip.delay: 500
                        }
                    }
                }
            }
            Rectangle { // the start, cut off
                visible: path.x < 0
                width: 24
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.surface }
                    GradientStop { position: 1; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0) }
                }
            }
        }
        // After a click on a drawing made in another file: that file's definition of it.
        PButton {
            objectName: "drawingDefinition"
            readonly property var offer: dock.preview.drawing.offer
            visible: offer !== null
            variant: "ghost"
            text: offer ? "Go to the definition in " + offer.definitionPath.replace(/^.*\//, "") : ""
            onClicked: dock.preview.drawing.goToDefinition()
        }
        ZoomBar { id: zoomBar; preview: dock.preview; slides: dock.slideMap }
        PButton {
            objectName: "dockFold"
            variant: "ghost"
            iconName: dock.folded ? "chevronUp" : "chevronDown"
            implicitWidth: 28
            opacity: dock.showing !== "" ? 1 : 0
            enabled: dock.showing !== ""
            onClicked: dock.folded = !dock.folded
            Accessible.name: dock.folded ? "Show the tool" : "Fold the tool away"
        }
        Item { Layout.preferredWidth: 2 }
    }

    // Where the tools go: the cards, the link card and the equation's source put themselves here
    // (each visible while it is the one shown); an error's tool is the dock's own.
    Item {
        id: area
        objectName: "dockTools"
        x: 10
        y: 4
        width: parent.width - 20
        height: dock.folded ? 0 : Math.min(dock.toolHeight, dock.maxToolHeight - 8)
        clip: true
        visible: !dock.folded
        // The height of the child that shows.
        readonly property real shownHeight: {
            let h = 0
            for (const child of children)
                if (child.visible)
                    h = Math.max(h, child.height)
            return h
        }

        ColumnLayout {
            id: errorTool
            visible: dock.showing === "error"
            width: parent.width
            spacing: 4
            readonly property var error: dock.errorAtCursor
            RowLayout {
                Layout.fillWidth: true
                UiText {
                    Layout.fillWidth: true
                    text: errorTool.error ? ErrorHelp.message(errorTool.error) + "  ·  line " + errorTool.error.line : ""
                    color: errorTool.error && errorTool.error.error ? Theme.dangerText : Theme.warningText
                    font.weight: Font.Medium
                    font.pixelSize: Theme.small
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                // The plain character, for a < or @ (or a delimiter) that was not meant as markup.
                PButton {
                    objectName: "dockPlainFix"
                    readonly property string character: errorTool.error ? dock.editor.textRange(errorTool.error.start, errorTool.error.start + 1) : ""
                    visible: errorTool.error !== null && "<@$*_[(".includes(character) && character !== ""
                    text: "Make it a plain " + character
                    onClicked: dock.editor.replaceRange(errorTool.error.start, errorTool.error.start, "\\")
                }
            }
            UiText {
                visible: text !== ""
                Layout.fillWidth: true
                text: errorTool.error ? ErrorHelp.hints(errorTool.error, Workspace.language.id) : ""
                color: Theme.muted
                font.pixelSize: Theme.small
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            UiText {
                Layout.fillWidth: true
                text: Workspace.errorsShownAsCode ? "Shown as code on the pages until it's fixed."
                                                  : "The pages show the text from before this error."
                color: Theme.faint
                font.pixelSize: Theme.small
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }
}
