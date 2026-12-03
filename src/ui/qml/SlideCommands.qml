import QtQuick
import PeerType
import "SlideText.js" as SlideText
import "SlideEdits.js" as SlideEdits

// The commands on whole slides (the palette's, the dock's, the Insert menu's and the outline's):
// select, delete, duplicate or move the slide at the cursor (or at a position), and new slides.
// Each is one edit of the source, one step to undo (SlideEdits.js says what it writes).
QtObject {
    id: commands
    required property var editor // EditorPane

    function text() { return editor.textRange(0, editor.length) }
    function slides() { return editor.path.endsWith(".typ") ? SlideText.slides(text()) : [] }

    // Runs a "slide-..." action at the cursor; false for any other (or one the pages run).
    function run(action) {
        if (!action.startsWith("slide-") || action === "slide-next" || action === "slide-previous")
            return false
        if (action.startsWith("slide-new"))
            newSlide(action.slice("slide-new".length).replace("-", "") || "plain")
        else
            runAt(action, editor.cursorPosition, editor.cursorPosition)
        return true
    }
    // An action on the slide at position, the cursor (at cursor) keeping its place in it.
    function runAt(action, position, cursor) {
        const t = text()
        const list = slides()
        const i = SlideText.slideAt(list, position)
        if (i < 0) {
            editor.showToast("The cursor is not in a slide (#slide or a slide's heading)")
            return
        }
        const s = list[i]
        if (action === "slide-select")
            editor.select(s.start, s.end)
        else if (action === "slide-delete")
            removeSlide(t, list, i)
        else if (action === "slide-duplicate")
            apply(SlideEdits.duplicate(t, s, cursor))
        else if (action === "slide-up" || action === "slide-down")
            apply(SlideEdits.move(t, list, i, action === "slide-up" ? -1 : 1, cursor))
        editor.forceEditorFocus()
    }
    // Slide i deleted, the cursor on the first text the pages show of the slide that takes its
    // place (the next, else the one before): the pages stay there, the cursor shown on them.
    function removeSlide(t, list, i) {
        const edit = SlideEdits.remove(t, list[i])
        const neighbour = i + 1 < list.length ? list[i + 1] : i > 0 ? list[i - 1] : null
        if (neighbour) {
            const shown = firstShown(neighbour)
            edit.cursor = shown > list[i].start ? shown - (edit.to - edit.from - edit.text.length) : shown
        }
        apply(edit)
    }
    // Where the pages (as last compiled) first show a slide's text: its first page's first text;
    // its start when they do not show it.
    function firstShown(slide) {
        const pages = Workspace.carets.areasOf(editor.path, slide.start, slide.end).map(a => a.page)
        const found = pages.length > 0 ? Workspace.carets.positionAt(Math.min(...pages), 0, 0) : null
        return found && found.path === editor.path && found.position >= slide.start && found.position <= slide.end
               ? found.position : slide.start
    }
    // The slide at position moved to before slide `before` (after the last: their number).
    function moveSlide(position, before) {
        const list = slides()
        apply(SlideEdits.moveTo(text(), list, SlideText.slideAt(list, position), before, position))
    }
    function newSlide(kind) {
        const edit = SlideEdits.newSlide(text(), slides(), editor.cursorPosition, kind)
        if (edit.block) {
            editor.insertBlock(edit.text, edit.cursor, edit.stops)
        } else {
            apply(edit)
            editor.sourceText.setStops(edit.stops, edit.from, edit.text.length)
        }
    }
    // An edit of slides, the cursor where it says; the pages then show the cursor's slide.
    function apply(edit) {
        if (!edit)
            return
        editor.replaceRange(edit.from, edit.to, edit.text)
        editor.setCursor(edit.cursor)
        editor.forceEditorFocus()
        editor.slideEdited()
    }
}
