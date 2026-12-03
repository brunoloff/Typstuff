import QtQuick
import PeerType
import "SlideText.js" as SlideText

// After an edit of whole slides (one duplicated, moved, deleted or added, a speaker note:
// SlideCommands), the pages show the slide the cursor is now in as soon as they show it,
// whichever side is active (from the outline, the source is): not the slide that was in view.
QtObject {
    id: follow
    required property var editor  // EditorPane
    required property var preview // PreviewPane
    property bool pending: false

    // The pages a slide's text shows on.
    function pagesOf(slide) {
        return slide ? Workspace.carets.areasOf(editor.path, slide.start, slide.end).map(a => a.page) : []
    }
    // A slide with no text yet (a new one, its title empty): the page between the slides around
    // it, once the pages have room for it there.
    function pageBetween(list, i) {
        const before = pagesOf(list[i - 1]), after = pagesOf(list[i + 1])
        const page = before.length > 0 ? Math.max(...before) + 1 : after.length > 0 ? Math.min(...after) - 1 : -1
        const room = page >= 0 && (after.length === 0 || page < Math.min(...after)) && (before.length === 0 || page > Math.max(...before))
        return room && page < preview.pageList.count ? [page] : []
    }
    // The cursor's slide on the pages once a compile has it there: the page my cursor is on
    // (the first, of a slide with steps), else the slide's first; false while it is not there.
    function show() {
        const list = SlideText.slides(editor.textRange(0, editor.length))
        const i = SlideText.slideAt(list, editor.cursorPosition)
        if (i < 0)
            return true
        const found = pagesOf(list[i])
        const pages = found.length > 0 ? found : pageBetween(list, i)
        if (pages.length === 0)
            return false
        const mine = preview.myCarets.filter(c => pages.indexOf(c.page) >= 0).sort((a, b) => a.page - b.page)
        if (mine.length > 0)
            preview.scrollTo(mine[0], "third")
        else if (preview.single)
            preview.showPage(Math.min(...pages))
        else
            preview.pageList.positionViewAtIndex(Math.min(...pages), ListView.Beginning)
        return true
    }
    readonly property Connections edits: Connections {
        target: follow.editor
        function onSlideEdited() { follow.pending = true; follow.giveUp.restart() }
    }
    readonly property Connections compiles: Connections {
        target: Workspace
        function onCompiled() { if (follow.pending) Qt.callLater(() => { if (follow.pending && follow.show()) follow.pending = false }) }
    }
    // A compile that never shows it (an error): the next one, much later, is not this edit's.
    readonly property Timer giveUp: Timer { interval: 10000; onTriggered: follow.pending = false }
}
