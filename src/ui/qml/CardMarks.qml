import QtQuick
import Typstuff

// A citation, reference or footnote mark under the mouse on the pages, underlined to say that
// it has a card; a click on it with the cursor already there (a click on it before, which put the
// cursor at the nearest place, maybe just beside it) opens the card, the cursor going inside it.
Item {
    id: marks
    required property var host // PageHover
    anchors.fill: parent

    // The mark under the mouse: {kind, start, end, inside, page, x, y, width, height} (the box in
    // points), or null.
    readonly property var hovered: {
        const f = host.found
        const p = host.place
        if (!f || !p || !host.editor.language.cards) // marks open cards
            return null
        // Text Typst makes ("Section 1", "[1]") maps to a place beside the source of the mark:
        // the places around are asked too, and the box tells which mark is under the mouse.
        for (const at of [f.position, f.position - 1, f.position + 1, f.position + 2]) {
            const mark = markAt(at)
            if (mark && mark.page === p.page && p.x >= mark.x - 1 && p.x <= mark.x + mark.width + 1
                    && p.y >= mark.y - 1 && p.y <= mark.y + mark.height + 1)
                return mark
        }
        return null
    }

    // The citation, reference or footnote around a source position, with where its mark shows
    // (from its start's caret to its end's, on one line), or null.
    function markAt(position) {
        const editor = host.editor
        if (position < 0 || position > editor.length)
            return null
        const info = editor.source.inspect(position)
        const call = (info.calls || [])[0]
        let mark = null
        if (info.reference) {
            const r = info.reference
            mark = { kind: "reference", start: r.range.start, end: r.range.end,
                     inside: (r.nameRange ? r.nameRange.start : r.range.start) + 1 }
        } else if (call && (call.name === "footnote" || call.name === "\\footnote")) {
            const open = editor.indexOf(call.name === "footnote" ? "[" : "{", call.range.start)
            mark = { kind: "footnote", start: call.range.start, end: call.range.end,
                     inside: open >= 0 && open < call.range.end ? open + 1 : call.range.start + 1 }
        }
        return mark ? boxed(mark) : null
    }
    function boxed(mark) {
        const a = Workspace.carets.caretAt(host.editor.path, mark.start)
        const b = Workspace.carets.caretAt(host.editor.path, mark.end)
        if (a.page === undefined || a.page !== b.page || Math.abs(a.top + a.height - b.top - b.height) > 1 || b.x <= a.x)
            return null
        return Object.assign(mark, { page: a.page, x: a.x, y: Math.min(a.top, b.top), width: b.x - a.x,
                                     height: Math.max(a.height, b.height) })
    }

    // The mark the last click on the pages was on (its start), or -1.
    property int clicked: -1
    // A click on the pages at (page, x, y) in points: true when it opened the mark's card.
    function open(page, x, y) {
        const m = hovered
        const on = m && m.page === page && x >= m.x - 1 && x <= m.x + m.width + 1 && y >= m.y - 1 && y <= m.y + m.height + 1
        const at = host.editor.cursorPosition
        const there = on && (clicked === m.start ? at >= m.start - 1 && at <= m.end + 1 : at >= m.start && at <= m.end)
        clicked = on && !there ? m.start : -1
        if (there)
            host.editor.setCursor(m.inside)
        return there
    }

    // The underline, and a faint ground under the mark.
    Rectangle {
        id: shade
        objectName: "cardMark"
        readonly property var mark: marks.hovered
        readonly property point at: {
            marks.host.list.contentY // moves with the pages
            marks.host.list.contentX
            return mark ? marks.host.viewPoint(mark.page, mark.x, mark.y) ?? Qt.point(-100, -100) : Qt.point(-100, -100)
        }
        readonly property real pageScale: mark ? marks.host.scaleOf(mark.page) : 1
        visible: mark !== null
        x: at.x - 1
        y: at.y
        width: mark ? mark.width * pageScale + 2 : 0
        height: mark ? mark.height * pageScale + 1 : 0
        radius: 2
        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10)
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1.5; color: Theme.accent }
    }
}
