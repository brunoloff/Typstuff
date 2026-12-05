import QtQuick
import Typstuff
import "LineMoves.js" as LineMoves
import "SectionMoves.js" as SectionMoves
import "Brackets.js" as Brackets
import "Sentences.js" as Sentences
import "Comments.js" as Comments
import "ListItems.js" as ListItems

// Editing helpers on the editor's text: words and lines for double and triple clicks, paragraphs
// for Ctrl+Up and Ctrl+Down, and Enter as a word processor's while the pages are active.
QtObject {
    id: helper
    required property TextEdit area
    required property var replaceRange // (from, to, text): one edit, one step to undo
    // The file's language (EditorPane.language): its brackets and comment marker.
    property var language: ({})
    property bool closeBrackets: true  // brackets and quotes typed in pairs in the source

    // Where a double click selects a word and a triple click a line, as the same clicks do here:
    // a word is a run of letters, digits and underscores (anything else is a word of one
    // character); a line runs between newlines. Alt+click on the pages selects a sentence.
    function unitBounds(position, unit) {
        const t = area.text
        if (unit === "sentence")
            return Sentences.bounds(t, position)
        if (unit === "line") {
            const end = t.indexOf("\n", position)
            return { from: t.lastIndexOf("\n", position - 1) + 1, to: end < 0 ? t.length : end }
        }
        // Letters (of any script with case), digits and underscores: Qt's JavaScript has no
        // Unicode classes in regular expressions.
        const word = c => c !== undefined && (c.toLowerCase() !== c.toUpperCase() || /[0-9_]/.test(c))
        let from = position
        let to = position
        if (word(t[position]) || word(t[position - 1])) {
            while (from > 0 && word(t[from - 1]))
                --from
            while (to < t.length && word(t[to]))
                ++to
        } else if (position < t.length) {
            to = position + 1
        }
        // A number is one word with its decimal point: 2.35, not 2 and 35.
        const digit = c => c !== undefined && /[0-9]/.test(c)
        while (from > 1 && t[from - 1] === "." && digit(t[from - 2]) && digit(t[from])) {
            from -= 2
            while (from > 0 && digit(t[from - 1]))
                --from
        }
        while (to + 1 < t.length && t[to] === "." && digit(t[to - 1]) && digit(t[to + 1])) {
            to += 2
            while (to < t.length && digit(t[to]))
                ++to
        }
        return { from: from, to: to }
    }
    // Home and End in the source: the ends of the line as written, not of its wrapped row. Home
    // goes to the first character that is not a space, and from there to the line's start.
    function lineEdge(direction, select) {
        const t = area.text
        const at = area.cursorPosition
        const start = t.lastIndexOf("\n", at - 1) + 1
        const end = t.indexOf("\n", at) < 0 ? t.length : t.indexOf("\n", at)
        let target = end
        if (direction < 0) {
            let first = start
            while (first < end && (t[first] === " " || t[first] === "\t"))
                ++first
            target = at === first ? start : first
        }
        if (select)
            area.moveCursorSelection(target, TextEdit.SelectCharacters)
        else
            area.cursorPosition = target
    }
    // Ctrl+Down: the start of the next paragraph; Ctrl+Up: the start of this one, or of the
    // one before when already there. Paragraphs are separated by blank lines.
    function paragraphFrom(direction, select) {
        const t = area.text
        let p = area.cursorPosition
        if (direction > 0) {
            const blank = t.indexOf("\n\n", p)
            p = blank < 0 ? t.length : blank
            while (p < t.length && t[p] === "\n")
                ++p
        } else {
            let i = p - 1
            while (i > 0 && t[i] === "\n")
                --i
            const blank = t.lastIndexOf("\n\n", i)
            p = blank < 0 ? 0 : blank + 2
            while (p < t.length && t[p] === "\n")
                ++p
        }
        if (select)
            area.moveCursorSelection(p, TextEdit.SelectCharacters)
        else
            area.cursorPosition = p
    }
    // Backspace with the pages active, in markup: spaces and newlines in a row show as one space
    // or one paragraph break, so the whole run goes, as what shows does. False when there is no
    // such run before the cursor (then Backspace is the usual one).
    function pageBackspace() {
        const at = area.cursorPosition
        const before = area.getText(Math.max(0, at - 400), at)
        let run = 0
        while (run < before.length && " \t\n\u2029".indexOf(before[before.length - 1 - run]) >= 0)
            ++run
        if (run < 2)
            return false
        area.remove(at - run, at)
        return true
    }
    // Backspace on the pages next to brackets, which show nothing there: never a closer alone
    // (Brackets.pageBackspaced).
    function closerBackspace() {
        const edit = Brackets.pageBackspaced(area.text, area.cursorPosition)
        if (!edit)
            return false
        if (edit.to > edit.from)
            area.remove(edit.from, edit.to)
        area.cursorPosition = edit.cursor
        return true
    }
    // Backspace on the pages after a symbol Typst draws from several characters (`--` as –,
    // `...` as …): the whole symbol goes, as it shows as one. (Math is edited in its own field.)
    readonly property var textShorthands: ["---", "--", "...", "-?"]
    function shorthandBackspace() {
        const at = area.cursorPosition
        const before = area.getText(Math.max(0, at - 3), at)
        const found = textShorthands.find(s => before.endsWith(s))
        if (!found)
            return false
        area.remove(at - found.length, at)
        return true
    }
    // Backspace on the pages at the start of a list item's text: the item's marker goes, as a
    // word processor takes a bullet away (not just the space after it, which would leave "-x");
    // an item with no text goes whole, the cursor to the end of the line before (an empty line
    // left there would show nothing on the pages).
    function markerBackspace() {
        const t = area.text
        const at = area.cursorPosition
        const lineStart = t.lastIndexOf("\n", at - 1) + 1
        if (!/^[ \t]*([-+]|\d+\.)[ \t]*$/.test(area.getText(lineStart, at)))
            return false
        const lineEnd = t.indexOf("\n", at) < 0 ? t.length : t.indexOf("\n", at)
        if (lineStart > 0 && t.substring(at, lineEnd).trim() === "")
            area.remove(lineStart - 1, lineEnd)
        else
            area.remove(lineStart, at)
        return true
    }
    // The keys that edit differently from a plain text editor; true when handled. Enter: on the
    // pages a word processor's (pageEnter); in the source's markup a list goes on (Shift+Enter
    // breaks the line there too). Backspace on the pages takes a whitespace run whole; Esc
    // clears a selection.
    function editKey(event, side, markup) {
        if (event.key === Qt.Key_Tab && event.modifiers === Qt.NoModifier && nextStop())
            return true
        if (bracketKey(event, side))
            return true
        const enter = (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                      && !(event.modifiers & Qt.ControlModifier)
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0
        if (event.key === Qt.Key_Slash && (event.modifiers & Qt.ControlModifier) && side === "source") {
            toggleComment()
            return true
        }
        if ((event.key === Qt.Key_Up || event.key === Qt.Key_Down) && event.modifiers === Qt.AltModifier) {
            moveLines(event.key === Qt.Key_Up ? -1 : 1, side === "page")
            return true
        }
        if (side === "page" && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab))
            return pageTab(event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1)
        if (enter && side === "page") {
            pageEnter(shift)
            return true
        }
        if (enter && markup)
            return shift ? breakLine() : listEnter()
        if (side === "page" && markup && event.key === Qt.Key_Backspace && event.modifiers === Qt.NoModifier
                && area.selectionStart === area.selectionEnd)
            return closerBackspace() || markerBackspace() || shorthandBackspace() || pageBackspace()
        if (event.key === Qt.Key_Escape && area.selectionStart !== area.selectionEnd) {
            area.cursorPosition = area.cursorPosition
            return true
        }
        return false
    }
    // The places still to fill in an insert just made ([{start, end}] from `at`, which `length`
    // characters were inserted at; none: null), for Tab to go to the next, its words selected.
    readonly property SnippetStops stops: SnippetStops { document: helper.area.textDocument }
    function setStops(places, at, length) {
        if (places && places.length > 0)
            stops.set(places.map(p => ({ start: at + p.start, end: at + p.end })), at, at + length)
        else
            stops.clear()
    }
    function nextStop() {
        const place = stops.next(area.cursorPosition)
        if (place.start === undefined)
            return false
        area.select(place.start, place.end)
        return true
    }
    // Brackets and quotes in pairs in the source (Brackets.js), unless the settings say not:
    // true when the key was taken. The closers it put in are kept, for typing them to step over.
    property var closers: []
    function bracketKey(event, side) {
        if (side !== "source" || !closeBrackets || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier)))
            return false
        if (event.key === Qt.Key_Backspace) {
            const both = area.selectionStart === area.selectionEnd ? Brackets.backspaced(area.text, area.cursorPosition, language.bracketPairs) : null
            if (both)
                replaceRange(both.from, both.to, "")
            return both !== null
        }
        const edit = event.text.length === 1 ? Brackets.typed(area.text, area.selectionStart, area.selectionEnd, event.text, closers, language.bracketPairs) : null
        if (!edit)
            return false
        if (edit.text !== "" || edit.to !== edit.from)
            replaceRange(edit.from, edit.to, edit.text)
        if (edit.selectFrom !== undefined)
            area.select(edit.selectFrom, edit.selectTo)
        else
            area.cursorPosition = edit.cursor
        closers = Brackets.liveClosers(area.text, area.cursorPosition, closers).concat(edit.closer ? [edit.closer] : [])
        return true
    }
    // Whether the cursor is in a string on its line (after an odd number of quotes): there
    // Ctrl+Space completes (fonts, paths) even in a call, whose closers are typed already.
    function inString() { return Brackets.closesOnLine(area.text, area.cursorPosition, "\"") }
    // Alt+Up and Alt+Down: the cursor's line, or the selected lines (on the pages its paragraph
    // or list item), moved past the line above or below, or past the paragraph beyond a blank
    // line (LineMoves.js); on a heading's line its whole section, past the next section of its
    // level (SectionMoves.js). The selection moves with them, one step to undo.
    function lineMove(text, from, to, direction, paragraph) {
        return SectionMoves.at(text, from, to, language.id) ? SectionMoves.move(text, from, to, direction, language.id)
                                                            : LineMoves.move(text, from, to, direction, paragraph)
    }
    function moveLines(direction, paragraph) {
        const cursor = area.cursorPosition
        const anchor = area.selectionStart === cursor ? area.selectionEnd : area.selectionStart
        const before = area.text
        const edit = lineMove(before, area.selectionStart, area.selectionEnd, direction, paragraph)
        if (!edit)
            return
        replaceRange(edit.from, edit.to, edit.text)
        area.cursorPosition = anchor + edit.shift
        area.moveCursorSelection(cursor + edit.shift, TextEdit.SelectCharacters)
        lastMove = { before: before, after: area.text, anchor: anchor, cursor: cursor }
    }
    // Ctrl+/: the cursor's line or the selected lines commented out, or back in (Comments.js),
    // one step to undo; the cursor stays on its text, a selection grows to the lines changed.
    function toggleComment() {
        const from = area.selectionStart, to = area.selectionEnd, cursor = area.cursorPosition
        const edit = Comments.toggle(area.text, from, to, language.commentMarker)
        if (!edit)
            return
        replaceRange(edit.from, edit.to, edit.text)
        if (from === to)
            area.cursorPosition = Math.max(edit.from, cursor + edit.shift)
        else
            area.select(edit.from, edit.from + edit.text.length)
    }
    // The last move, so that undoing it puts the selection back on the lines that moved (the
    // text's undo leaves the cursor at the end of the lines changed).
    property var lastMove: null
    readonly property Connections undoneMove: Connections {
        target: helper.area
        function onTextChanged() {
            const m = helper.lastMove
            if (!m || helper.area.length === m.after.length && helper.area.text === m.after)
                return
            helper.lastMove = null
            if (helper.area.length === m.before.length && helper.area.text === m.before)
                Qt.callLater(() => {
                    helper.area.cursorPosition = m.anchor
                    helper.area.moveCursorSelection(m.cursor, TextEdit.SelectCharacters)
                })
        }
    }
    // Tab and Shift+Tab on the pages (a table's cells take them first): a list item goes a level
    // in or out, as in a word processor; anywhere else nothing (a tab in a word shows as a gap).
    function pageTab(direction) {
        const t = area.text
        const at = area.cursorPosition
        const lineStart = t.lastIndexOf("\n", at - 1) + 1
        const lineEnd = t.indexOf("\n", at) < 0 ? t.length : t.indexOf("\n", at)
        const item = /^([ \t]*)([-+]|\d+\.)[ \t]/.exec(t.substring(lineStart, lineEnd))
        if (item && direction > 0)
            area.insert(lineStart, "  ")
        else if (item && item[1].length > 0)
            area.remove(lineStart, lineStart + Math.min(2, item[1].length))
        return true
    }
    function removeSelection() {
        if (area.selectionStart !== area.selectionEnd)
            area.remove(area.selectionStart, area.selectionEnd)
    }
    // A line break (Typst's \, LaTeX's \\), the text going on on the next line (at a line's end,
    // that line's own newline is the one after it: another would end the paragraph).
    function breakLine() {
        removeSelection()
        const at = area.cursorPosition
        const mark = language.id === "latex" ? "\\\\" : "\\"
        if (area.getText(at, at + 1) === "\n") {
            area.insert(at, mark)
            area.cursorPosition = at + mark.length + 1
        } else {
            area.insert(at, mark + "\n")
        }
        return true
    }
    // In a list item, a new item with the same marker (the next number; LaTeX's \item), or on an
    // empty item the list's end (in LaTeX, past the list's \end); false outside lists.
    function listEnter() {
        const t = area.text
        const at = area.cursorPosition
        const lineStart = t.lastIndexOf("\n", at - 1) + 1
        const lineEnd = t.indexOf("\n", at) < 0 ? t.length : t.indexOf("\n", at)
        const line = t.substring(lineStart, lineEnd)
        const item = ListItems.itemOf(line, language.id)
        if (!item || at < lineStart + item.length - 1)
            return false
        removeSelection()
        if (ListItems.empty(line, item)) {
            const out = language.id === "latex" ? ListItems.leaving(t, lineStart, lineEnd) : null
            if (out) {
                replaceRange(out.from, out.to, out.text)
                area.cursorPosition = out.cursor
                return true
            }
            area.remove(lineStart, lineStart + item.length) // an empty item: the list ends
            area.insert(area.cursorPosition, "\n")
        } else {
            const start = area.cursorPosition + 1 + item.indent.length
            area.insert(area.cursorPosition, "\n" + item.indent + ListItems.next(item.marker, language.id) + " ")
            autoMarker = { start, end: area.cursorPosition }
        }
        return true
    }
    // Enter on the pages at the end of an item's words, where the item is one argument of a call
    // on a line of its own (`uncover("7-", bullet[…]),` in a #stack): a new item like it on the
    // next line, empty, the cursor in it, as Enter in a list starts a new item.
    function itemEnter() {
        const t = area.text
        const at = area.cursorPosition
        const lineEnd = t.indexOf("\n", at) < 0 ? t.length : t.indexOf("\n", at)
        const rest = t.substring(at, lineEnd)
        if (area.selectionStart !== area.selectionEnd || !/^\][\])]*,\s*$/.test(rest))
            return false
        let open = at - 1
        for (let depth = 0; open >= 0 && t[open] !== "\n"; --open) {
            if (t[open] === "]")
                ++depth
            else if (t[open] === "[" && depth-- === 0)
                break
        }
        const lineStart = t.lastIndexOf("\n", at - 1) + 1
        const head = t.substring(lineStart, open + 1)
        if (open < lineStart || !/^\s*#?[\w.-]+[(\[]/.test(head))
            return false
        area.insert(lineEnd, "\n" + head + rest.replace(/\s+$/, ""))
        area.cursorPosition = lineEnd + 1 + head.length
        return true
    }
    // The marker Enter just put on a list's new line: typed again ("- " out of habit, or "= " for
    // a heading after the list), or a closing bracket (the list was a call's last argument), it
    // is replaced, not doubled. Any other key keeps it.
    property var autoMarker: null
    function typedOverMarker(event) {
        const marker = autoMarker
        if (!marker || event.text === "")
            return
        autoMarker = null
        if (area.cursorPosition === marker.end && area.selectionStart === area.selectionEnd
                && event.text.length === 1 && ListItems.typedOver(language.id).includes(event.text))
            area.remove(marker.start, marker.end)
    }
    // Enter with the pages active, as a word processor's: a new paragraph, or in a list a new
    // item (an empty item ends the list); Shift+Enter breaks the line.
    function pageEnter(lineBreak) {
        if (lineBreak) {
            breakLine()
            return
        }
        if (!listEnter() && !itemEnter()) {
            removeSelection()
            // A paragraph is already starting here (a blank line before the cursor): another
            // Enter would only add blank lines, which show as nothing.
            const at = area.cursorPosition
            if (!/\n[ \t]*\n[ \t]*$/.test(area.getText(Math.max(0, at - 40), at)))
                area.insert(at, "\n\n")
        }
    }
}
