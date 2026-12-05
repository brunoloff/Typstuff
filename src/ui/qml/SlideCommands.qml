import QtQuick
import Typstuff
import "SlideText.js" as SlideText
import "SlideEdits.js" as SlideEdits
import "SlideCount.js" as SlideCount

// The commands on whole slides (the palette's, the dock's, the Insert menu's and the outline's):
// select, delete, duplicate or move the slide at the cursor (or at a position), and new slides.
// Each is one edit of the source, one step to undo (SlideEdits.js says what it writes), said in
// a toast with Undo wherever it was asked for.
QtObject {
    id: commands
    required property var editor // EditorPane

    function text() { return editor.textRange(0, editor.length) }
    function slides() { return editor.language.slides ? SlideText.slides(text(), editor.language.id) : [] }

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
            editor.showToast(editor.language.id === "latex" ? "The cursor is not in a slide (a beamer frame)"
                                                            : "The cursor is not in a slide (#slide or a slide's heading)")
            return
        }
        const s = list[i]
        const edit = action === "slide-delete" ? removal(t, list, i)
                   : action === "slide-duplicate" ? SlideEdits.duplicate(t, s, cursor)
                   : action === "slide-up" || action === "slide-down" ? SlideEdits.move(t, list, i, action === "slide-up" ? -1 : 1, cursor)
                   : null
        if (action === "slide-select")
            editor.select(s.start, s.end)
        if (!edit) {
            editor.forceEditorFocus()
            return
        }
        said(action, titleOf(s))
        apply(edit) // the last: the edit can take this away with the dock's slide bar
    }
    readonly property var done: ({ "slide-delete": "Deleted", "slide-duplicate": "Duplicated",
                                   "slide-up": "Moved up", "slide-down": "Moved down", "slide-move": "Moved" })
    // A slide's title as the outline shows it, "" when it has none there.
    function titleOf(slide) {
        const entry = Workspace.outline.find(e => e.kind === "heading" && e.path === editor.path
                                             && e.position >= slide.start && e.position <= slide.end)
        return entry ? entry.text : ""
    }
    // "Deleted slide 'Its title' · Undo" along the bottom of the source.
    function said(action, title) {
        const short = title.length > 32 ? title.slice(0, 31) + "…" : title
        const pane = editor // the toast's Undo outlives this object
        pane.showToast(done[action] + (short !== "" ? " slide “" + short + "”" : " the slide"),
                       [{ text: "Undo", run: () => pane.undo() }])
    }
    // The edit deleting slide i, the cursor on the first text the pages show of the slide that
    // takes its place (the next, else the one before): the pages stay there, the cursor shown on
    // them.
    function removal(t, list, i) {
        const edit = SlideEdits.remove(t, list[i])
        const neighbour = i + 1 < list.length ? list[i + 1] : i > 0 ? list[i - 1] : null
        if (neighbour) {
            const shown = firstShown(neighbour)
            edit.cursor = shown > list[i].start ? shown - (edit.to - edit.from - edit.text.length) : shown
        }
        return edit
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
        const i = SlideText.slideAt(list, position)
        const edit = SlideEdits.moveTo(text(), list, i, before, position)
        if (edit)
            said("slide-move", titleOf(list[i]))
        apply(edit)
    }
    function newSlide(kind) {
        const edit = SlideEdits.newSlide(text(), slides(), editor.cursorPosition, kind, editor.language.id)
        if (edit.block) {
            editor.insertBlock(edit.text, edit.cursor, edit.stops)
        } else {
            apply(edit)
            editor.sourceText.setStops(edit.stops, edit.from, edit.text.length)
        }
    }
    // The typslides slide at position given the `subslides:` that shows every step and no page
    // more (written, changed or taken away: SlideCount.js), said with Undo; the cursor after it.
    function fitSteps(position) {
        const t = text()
        const list = slides()
        const i = SlideText.slideAt(list, position)
        const wanted = i < 0 ? null : SlideCount.offer(t, list[i])
        if (!wanted)
            return
        const pane = editor
        pane.showToast(SlideCount.done(wanted), [{ text: "Undo", run: () => pane.undo() }])
        apply(SlideCount.edit(t, list[i], wanted))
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
