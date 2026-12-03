pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Typstuff
import "ErrorHelp.js" as ErrorHelp

// The compile's errors on one page, while the pages are from before them: what was typed since
// (which they cannot show) drawn where it goes, marked as not compiled; a wavy line under each
// other error the page shows; and a card with what Typst says while the text cursor is in an
// error or the mouse is over one. Below cutPx, everything moves down by gap (as the cursors).
Item {
    id: errors
    required property int pageIndex
    required property real pageScale
    required property string cursorPath  // the file and place of the text cursor
    required property int cursor
    property bool pageActive: false
    property bool quiet: true            // not typing, no completions: the cursor's card may show
    property bool completionsOpen: false // then no card at all
    property bool docked: false          // the dock along the bottom shows the cursor's error instead
    property real cutPx: 0
    property real gap: 0
    function shifted(y) { return gap > 0 && y >= cutPx ? y + gap : y }

    readonly property bool failing: Workspace.errorCount > 0
    readonly property var ahead: Workspace.carets.typedAhead
    // Errors shown as code leave the pages up to date: what was typed shows with the next compile.
    readonly property bool pagesHeldBack: failing && !Workspace.errorsShownAsCode
    readonly property bool aheadHere: pagesHeldBack && ahead.page === pageIndex && ahead.text !== undefined
    // The diagnostics shown on this page (not in the typed text: that is the chip), placed.
    readonly property var marks: {
        if (!failing)
            return []
        const out = []
        for (const d of Workspace.diagnostics) {
            if (aheadHere && d.path === ahead.path && d.start >= ahead.start && d.start <= ahead.end)
                continue
            const from = Workspace.carets.caretAt(d.path, d.start)
            if (from.page !== pageIndex)
                continue
            const to = Workspace.carets.caretAt(d.path, Math.max(d.end, d.start))
            const sameLine = to.page === from.page && Math.abs(to.top - from.top) < 1
            out.push({ d: d, x: from.x, top: from.top, height: from.height,
                       width: sameLine ? Math.max(4, to.x - from.x) : 12 })
        }
        return out
    }
    // The diagnostics in the typed text, for the chip's card.
    readonly property var aheadDiagnostics: aheadHere
        ? Workspace.diagnostics.filter(d => d.path === ahead.path && d.start >= ahead.start && d.start <= ahead.end) : []
    property var hovered: null   // the diagnostics under the mouse, with where: {list, x, y}
    // What was under the mouse is gone or changed (fixed, recompiled): its card goes too; a mark
    // made again under a still mouse does not say so itself.
    onMarksChanged: hovered = null
    onAheadDiagnosticsChanged: hovered = null
    // What the card shows: the error the text cursor is in (on the page side), else the hovered.
    readonly property var card: {
        if (completionsOpen)
            return null
        if (pageActive && quiet) {
            const inAhead = aheadDiagnostics.filter(d => cursor >= d.start && cursor <= Math.max(d.end, ahead.end))
            if (aheadHere && cursorPath === ahead.path && inAhead.length > 0)
                return { list: inAhead, x: ahead.x * pageScale, y: shifted((ahead.top + ahead.height) * pageScale) }
            for (const m of marks)
                if (m.d.path === cursorPath && cursor >= m.d.start && cursor <= Math.max(m.d.end, m.d.start))
                    return { list: [m.d], x: m.x * pageScale, y: shifted((m.top + m.height) * pageScale) }
        }
        return hovered
    }

    // What was typed, where it goes: on the old page, marked as not compiled yet.
    Rectangle {
        id: chip
        objectName: "typedAhead"
        visible: errors.aheadHere
        readonly property real s: errors.pageScale
        x: (errors.ahead.x || 0) * s
        y: errors.shifted((errors.ahead.top || 0) * s)
        width: Math.max(0, Math.min(typed.implicitWidth + 4, errors.width - x - 4))
        height: Math.max(8, (errors.ahead.height || 0) * s)
        color: "#FFFFFF"
        Rectangle { anchors.fill: parent; color: Theme.dangerBg; opacity: 0.6 }
        Text {
            id: typed
            anchors.left: parent.left
            anchors.leftMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 4
            text: (errors.ahead.text || "").replace(/\n+/g, " ⏎ ")
            elide: Text.ElideLeft
            color: "#7A2A2A"
            font.family: "Libertinus Serif" // as Typst sets text by default
            font.pixelSize: Math.max(6, chip.height * 0.72)
        }
        Row { // a dashed underline
            anchors.bottom: parent.bottom
            spacing: 2
            Repeater {
                model: Math.max(0, Math.ceil(chip.width / 5))
                Rectangle { width: 3; height: 1.5; color: Theme.dangerText }
            }
        }
        HoverHandler {
            onHoveredChanged: errors.hovered = hovered && errors.aheadDiagnostics.length > 0
                ? { list: errors.aheadDiagnostics, x: chip.x, y: chip.y + chip.height } : null
        }
    }

    // The other errors on this page.
    Repeater {
        model: errors.marks
        delegate: Canvas {
            id: wave
            objectName: "pageWave"
            required property var modelData
            x: modelData.x * errors.pageScale
            y: errors.shifted((modelData.top + modelData.height) * errors.pageScale) - 3
            width: modelData.width * errors.pageScale
            height: 4
            onWidthChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                ctx.strokeStyle = modelData.d.error ? Theme.dangerText : Theme.warningText
                ctx.lineWidth = 1.2
                ctx.beginPath()
                for (let x = 0; x <= width; x += 2)
                    ctx.lineTo(x, (x / 2) % 2 === 0 ? 3.2 : 0.8)
                ctx.stroke()
            }
            HoverHandler {
                margin: 6
                onHoveredChanged: errors.hovered = hovered ? { list: [wave.modelData.d], x: wave.x, y: wave.y + 4 } : null
            }
        }
    }

    // The card shown on the page: the cursor's error goes to the dock when there is one, so
    // only the mouse's here then.
    readonly property var shown: docked ? (completionsOpen ? null : hovered) : card
    readonly property alias cardPopup: cardPopup // for the app's tests
    T.Popup {
        id: cardPopup
        objectName: "pageErrorCard"
        visible: errors.shown !== null && errors.shown.list.length > 0
        x: errors.shown ? Math.max(0, Math.min(errors.shown.x - 12, errors.width - width - 4)) : 0
        y: errors.shown ? errors.shown.y + 6 : 0
        width: Math.min(420, errors.width - 8)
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
            UiText {
                Layout.fillWidth: true
                text: Workspace.errorsShownAsCode ? "Shown as code on the pages until it's fixed."
                                                  : "The pages show the text from before this error."
                color: Theme.faint
                font.pixelSize: Theme.small
            }
            Repeater {
                model: errors.shown ? errors.shown.list.slice(0, 3) : []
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
                        text: ErrorHelp.hints(entry.modelData)
                        color: Theme.muted
                        font.pixelSize: Theme.small
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                }
            }
        }
    }
}
