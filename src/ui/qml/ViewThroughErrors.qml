import QtQuick
import Typstuff

// While errors are shown as code, the pages from the error on are one run of code, often a
// single page, and the view falls back to the top. The view from before the errors is kept and
// given back once they are fixed: around my cursor if it was in view then, else the same page.
QtObject {
    id: keeper
    required property var preview // PreviewPane
    required property ListView list
    // The last view while the pages were whole: {page, offset, count, cursorPage, cursorShown}.
    property var before: null
    // From the errors until the view is given back; "caret" while waiting for my caret.
    property string holding: ""

    function record() {
        if (Workspace.errorsShownAsCode || holding !== "" || list.count === 0)
            return
        // One page at a time, the page is centred: the list's top edge is in the gap above it.
        const page = preview.single ? preview.shownPage : Math.max(0, list.indexAt(list.width / 2, list.contentY + 1))
        const item = list.itemAtIndex(page)
        const mine = Workspace.carets.carets.filter(c => c.mine) // as now, not a binding behind
        const caret = mine.length > 0 ? preview.myCaret(mine) : null
        before = { page: page, offset: item ? list.contentY - item.y : 0, count: list.count,
                   cursorPage: caret ? caret.page : -1, cursorShown: caret !== null && preview.inView(caret, 0) }
    }
    function giveBack() {
        const view = before
        holding = ""
        if (!view)
            return
        if (view.cursorShown) { // once my caret is placed on the new pages
            holding = "caret"
            return
        }
        // Pages added or taken away before it, where the cursor was: the same page as before.
        const page = Math.max(0, Math.min(view.page + (view.cursorPage >= 0 && view.cursorPage < view.page
                                                       ? list.count - view.count : 0), list.count - 1))
        if (preview.single) {
            preview.showPage(page)
            return
        }
        list.positionViewAtIndex(page, ListView.Beginning)
        list.contentY += view.offset
    }
    function compiled() {
        if (Workspace.errorsShownAsCode)
            holding = "errors"
        else if (holding === "errors")
            Qt.callLater(giveBack) // once the pages are laid out again
        else
            record()
    }
    function caretsPlaced() {
        const mine = Workspace.carets.carets.filter(c => c.mine) // as now, not a binding behind
        if (holding === "caret" && mine.length > 0) {
            holding = ""
            // Where it was in view, the view stays: scrolled to a third, the pages jumped as
            // the error went (a formula fixed in the dock, its field closed).
            const caret = preview.myCaret(mine)
            if (!preview.inView(caret, 0))
                preview.scrollTo(caret, "third")
        }
        record()
    }

    readonly property Connections compiles: Connections {
        target: Workspace
        function onCompiled() { keeper.compiled() }
    }
    readonly property Connections scrolls: Connections {
        target: keeper.list
        function onContentYChanged() { keeper.record() }
    }
    readonly property Connections carets: Connections {
        target: Workspace.carets
        function onCaretsChanged() { keeper.caretsPlaced() }
    }
}
