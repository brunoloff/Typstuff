import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Typstuff
import "ErrorHelp.js" as ErrorHelp
import "TextPlaces.js" as TextPlaces

// The compile's errors and warnings in the source, laid over its text: a wavy line under each
// (red, or amber for a warning; one that runs on to the end of the file only to the end of its
// line), and, while the cursor is on one (or at its edges) or the mouse is over its line or its
// mark by the line number, a card under the line with what Typst says, and a way to ask the AI
// assistant to fix it.
Item {
    id: errors
    required property var area      // the source's text area (this item fills it)
    required property string path   // the file it shows
    required property bool active   // the source is the side being typed in
    // Where the mouse is over the text (the navigation layer above hears it) or the gutter.
    property point mouse: Qt.point(-1, -1)
    property int gutterLine: -1
    property bool quiet: true            // not typing, no completions: the cursor's card may show
    property bool completionsOpen: false // then no card at all
    property Flickable view: null        // what shows the text: the card stays inside it
    readonly property int hoveredLine: gutterLine > 0 ? gutterLine : mouse.x >= 0 ? lineAt(mouse.y) : -1

    readonly property var here: Workspace.diagnostics.filter(d => d.path === path)
    readonly property var errorLines: here.filter(d => d.error).map(d => d.line)
    readonly property var warningLines: here.filter(d => !d.error).map(d => d.line)
    // What the card shows: those the cursor is on, else those of the hovered line.
    readonly property var shown: {
        if (completionsOpen)
            return []
        const cursor = area.cursorPosition
        const atCursor = here.filter(d => d.start <= cursor && cursor <= Math.max(d.end, d.start))
        if (atCursor.length > 0 && active && quiet)
            return atCursor
        return hoveredLine > 0 ? here.filter(d => d.line === hoveredLine) : []
    }

    // Whether a height in this item is within the view as it is scrolled now.
    function inView(y) {
        if (!view)
            return true
        const shown = mapToItem(view, 0, y).y + 0 * view.contentY // the scroll read: followed
        return shown >= 0 && shown <= view.height
    }
    function lineAt(y) {
        const position = area.positionAt(0, y)
        return area.text.slice(0, position).split("\n").length // (getText separates lines otherwise)
    }
    // A diagnostic's stretch on its first line: [start, end] (a point gets a little width).
    function stretch(d) {
        const text = area.text
        const start = Math.min(d.start, text.length)
        let lineEnd = text.indexOf("\n", start)
        if (lineEnd < 0)
            lineEnd = text.length
        return { start: start, end: Math.min(Math.max(d.end, start), lineEnd) }
    }

    Repeater {
        model: errors.here
        delegate: Canvas {
            id: wave
            required property var modelData
            readonly property var range: errors.stretch(modelData)
            readonly property rect from: TextPlaces.rectOf(errors.area, range.start)
            readonly property rect to: TextPlaces.rectOf(errors.area, range.end)
            readonly property bool point: range.end <= range.start
            objectName: "wave"
            x: point ? from.x - 3 : from.x
            y: from.y + from.height - 3
            width: point ? 7 : Math.max(6, to.x - from.x)
            height: 4
            onWidthChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                ctx.strokeStyle = modelData.error ? Theme.dangerText : Theme.warningText
                ctx.lineWidth = 1.2
                ctx.beginPath()
                for (let x = 0; x <= width; x += 2)
                    ctx.lineTo(x, (x / 2) % 2 === 0 ? 3.2 : 0.8)
                ctx.stroke()
            }
        }
    }

    T.Popup {
        id: card
        objectName: "errorCard"
        visible: errors.shown.length > 0
        readonly property var first: errors.shown.length > 0 ? errors.shown[0] : null
        readonly property rect line: first ? TextPlaces.rectOf(errors.area, Math.min(first.start, errors.area.length))
                                           : Qt.rect(0, 0, 0, 0)
        x: Math.max(0, Math.min(line.x - 12, errors.area.width - width - 8))
        // Under the line, or over it when the view has no room for it under (the last lines).
        readonly property real under: line.y + line.height + 4
        readonly property real over: line.y - height - 4
        y: errors.inView(under + height) || !errors.inView(over) ? under : over
        width: Math.min(460, errors.area.width - 16)
        implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
        padding: 10
        focus: false
        closePolicy: T.Popup.NoAutoClose
        background: Rectangle {
            color: Theme.surface
            radius: Theme.menuRadius
            border.width: 1
            border.color: Theme.borderStrong
        }
        contentItem: ColumnLayout {
            spacing: 6
            Repeater {
                model: errors.shown.slice(0, 3)
                delegate: ColumnLayout {
                    id: entry
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 2
                    UiText {
                        Layout.fillWidth: true
                        text: ErrorHelp.message(entry.modelData) + "  ·  line " + entry.modelData.line
                        color: entry.modelData.error ? Theme.dangerText : Theme.warningText
                        font.weight: Font.Medium
                        font.pixelSize: Theme.small
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                    UiText {
                        visible: text !== ""
                        Layout.fillWidth: true
                        text: ErrorHelp.hints(entry.modelData, Workspace.language.id)
                        color: Theme.muted
                        font.pixelSize: Theme.small
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                    PButton {
                        objectName: "aiFix"
                        variant: "ghost"
                        iconName: "sparkles"
                        text: "Ask AI to fix"
                        implicitHeight: 24
                        font.pixelSize: Theme.small
                        onClicked: window.askAiToFix(entry.modelData, ErrorHelp.message(entry.modelData)
                                                     + (ErrorHelp.hints(entry.modelData, Workspace.language.id) !== "" ? " Hint: " + ErrorHelp.hints(entry.modelData, Workspace.language.id) : ""))
                    }
                }
            }
        }
    }
}
