import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff

// The compiled pages on the desk, redrawn only where they changed, with the editors' cursors and
// selections. Clicking puts the cursor there and makes the pages the active side (Ctrl+click:
// the source), dragging selects. While the pages are active and the cursor is in an equation,
// the source lens opens under it. While the history previews a commit, a banner says so.
Rectangle {
    id: preview
    color: Theme.desk
    property real zoom: 1.0
    readonly property PageZoom zoomer: PageZoom { preview: preview }
    function zoomBy(steps) { zoomer.by(steps) }
    readonly property real fitWidth: Math.max(100, pages.width - 48)
    // One page at a time (View → Single page, for slides): each fitted to the view, centred,
    // the wheel and PgUp/PgDn stepping a page, the cursor moving to another page showing it.
    readonly property bool single: Workspace.settings.singlePage
    readonly property real fitHeight: Math.max(100, singleView.height - 32)
    readonly property SinglePageView singleView: SinglePageView {
        list: pages
        height: pages.height + pageDock.height - pageDock.barHeight
    }
    property int shownPage: 0
    // A page zoomed taller than the view shows from its top, or its bottom (fromEnd, going back
    // to it), or around a caret on it.
    property bool shownFromEnd: false
    property var shownCaret: null
    function showPage(index, fromEnd, caret) {
        if (pages.count === 0)
            return
        shownPage = Math.max(0, Math.min(index, pages.count - 1))
        shownFromEnd = fromEnd === true
        shownCaret = caret ?? null
        pages.forceLayout()
        if (!pages.itemAtIndex(shownPage))
            pages.positionViewAtIndex(shownPage, ListView.Center) // makes the page's item
        centreShownPage() // in place before the next frame: centred in the list first, it shook
        Qt.callLater(centreShownPage)
    }
    // Pages far off are placed by estimate until they are made (as when the view changes): once
    // they are, the page shown is put in place again, not left on a gap between pages.
    function centreShownPage() {
        if (!single)
            return
        const item = pages.itemAtIndex(shownPage)
        if (!item) {
            pages.positionViewAtIndex(shownPage, ListView.Center)
            return
        }
        const c = shownCaret && shownCaret.page === shownPage ? shownCaret : null
        singleView.place(item, shownFromEnd, c ? c.top * item.pageScale : undefined) // qmllint disable missing-property
    }
    // The keyboard back to the text, on the side it was (after the page field, say).
    function keysBack() { editor.forceEditorFocus() }
    // The pages changed in number (an error shows the rest as code, a slide was added): the page
    // counted stays the one in view, the last if there are fewer now.
    function keepShownPage() {
        if (!single || pages.count === 0)
            return
        shownPage = Math.min(shownPage, pages.count - 1)
        Qt.callLater(centreShownPage)
    }
    // PgDn / PgUp one page at a time: a page on, or back, with the cursor on its first text (the
    // wheel and the arrows under the pages only show another page; typing shows the cursor's).
    // Going to a page typed (always) takes the cursor there even if that page is the one shown.
    function stepPage(direction, always) {
        const before = shownPage
        showPage(shownPage + direction)
        if (shownPage === before && always !== true)
            return
        const found = Workspace.carets.positionAt(shownPage, 0, 0)
        if (found.path === editor.path)
            motion.moveTo(found.position, false, shownPage) // this page's copy (an animated slide)
    }
    // Into one page at a time: the cursor's page (else the one in the middle of the view). Out
    // of it: the pages around my cursor (else the page that was shown).
    onSingleChanged: Qt.callLater(() => {
        if (single) {
            showPage(myCarets.length > 0 ? nearestCaret(myCarets).page
                                         : Math.max(0, pages.indexAt(pages.width / 2, pages.contentY + pages.height / 2)))
            return
        }
        pages.forceLayout()
        if (myCarets.some(c => c.page === shownPage))
            motion.onPage = shownPage // of an animated slide, the copy that was shown
        if (myCarets.length > 0)
            scrollTo(myCaret(myCarets), "third")
        else
            pages.positionViewAtIndex(shownPage, ListView.Beginning)
    })
    onZoomChanged: if (single) Qt.callLater(() => showPage(shownPage))
    // The view resized (not the dock growing, which singleView.height leaves alone): the page
    // fitted again, or a taller one kept in its range.
    onFitHeightChanged: if (single) Qt.callLater(() => showPage(shownPage, shownFromEnd))
    onFitWidthChanged: if (single) Qt.callLater(() => showPage(shownPage, shownFromEnd)) // wider: the page grows
    readonly property var myCarets: Workspace.carets.carets.filter(c => c.mine)
    // My cursor shown on several pages (an animated slide's copies): the copy it is on, the
    // one the view and the arrow keys follow; -1 when it shows once or not at all.
    readonly property int myCopyPage: myCarets.length > 1 ? myCaret(myCarets).page : -1
    readonly property ViewThroughErrors viewKeeper: ViewThroughErrors { preview: preview; list: pages }

    required property var editor // EditorPane, for the source lens
    property string side: "source" // where the cursor is active
    property bool nameShown: false // my name by my cursor, for a moment after a switch

    signal pulseCursor()
    signal sideRequested(string side)
    signal toggleSideRequested()
    // A selection made on the pages, for the editor.
    signal selectInSource(string path, int anchor, int position)
    // A double or triple click on the pages: the word or line at a source position.
    signal selectUnitInSource(string path, int position, string unit)

    // Ctrl+Enter: scrolls to my cursor on the pages, unless it is in view already (the place
    // nearest the page in view, for text shown more than once), and rings it.
    function revealCursor() {
        if (myCarets.length === 0)
            return
        const target = nearestCaret(myCarets)
        if (!inView(target, 8))
            scrollTo(target, "third")
        Qt.callLater(preview.pulseCursor)
    }
    // A place in a file (a heading chosen in the outline, a search result) brought into view.
    function showPlace(path, position) {
        const caret = Workspace.carets.caretAt(path, position)
        if (caret.page !== undefined)
            scrollTo(caret, "third")
    }
    // For a place that shows nothing on the pages (a #slide( call's start, as the outline gives
    // it): the first text after it that does, its title say, rather than the text before it on
    // the slide before; else (that text on a page past its call's: a slide of an image alone)
    // the place itself.
    function shownFrom(path, position) {
        if (Workspace.carets.caretAt(path, position).exact !== false)
            return position
        const own = Workspace.carets.pageAt(path, position)
        for (let p = position + 1; p < position + 400; ++p) {
            const caret = Workspace.carets.caretAt(path, p)
            if (caret.exact)
                return own >= 0 && caret.page > own ? position : p
        }
        return position
    }
    // My caret as the keys left it: of text shown on several pages (a table's repeated header),
    // the copy they moved to, else the one nearest the view.
    function myCaret(mine) {
        return mine.find(c => c.page === motion.onPage) ?? nearestCaret(mine)
    }
    // Of carets for the same place, the one on the page nearest the page in view.
    function nearestCaret(carets) {
        const shown = Math.max(0, pages.indexAt(pages.width / 2, pages.contentY + pages.height / 2))
        let target = carets[0]
        for (const c of carets)
            if (Math.abs(c.page - shown) < Math.abs(target.page - shown))
                target = c
        return target
    }
    // Whether a caret is in view, at least margin pixels from the edges.
    function inView(caret, margin) {
        if (single && caret.page !== shownPage)
            return false
        const item = pages.itemAtIndex(caret.page)
        if (!item)
            return false
        const top = item.y + caret.top * item.pageScale // qmllint disable missing-property
        const bottom = top + caret.height * item.pageScale // qmllint disable missing-property
        return top >= pages.contentY + margin && bottom <= pages.contentY + pages.height - margin
    }
    // Scrolls a caret into view: a third of the way down ("third"), or just inside the edge it
    // went past ("edge", as the cursor moves along the pages).
    function scrollTo(caret, how) {
        if (single) {
            const shown = pages.itemAtIndex(shownPage)
            if (caret.page !== shownPage || how === "third" || !shown)
                showPage(caret.page, false, caret)
            else
                singleView.reveal(shown, caret.top * shown.pageScale, (caret.top + caret.height) * shown.pageScale) // qmllint disable missing-property
            return
        }
        let item = pages.itemAtIndex(caret.page)
        if (!item) {
            pages.positionViewAtIndex(caret.page, ListView.Beginning)
            item = pages.itemAtIndex(caret.page)
        }
        if (!item)
            return
        const margin = 32
        const top = item.y + caret.top * item.pageScale // qmllint disable missing-property
        const bottom = top + caret.height * item.pageScale // qmllint disable missing-property
        let wanted = top - pages.height / 3
        if (how === "edge") {
            if (top < pages.contentY + margin)
                wanted = top - margin
            else if (bottom > pages.contentY + pages.height - margin)
                wanted = bottom - pages.height + margin
            else
                return
        }
        const lowest = pages.originY - pages.topMargin
        const highest = pages.originY + pages.contentHeight + pages.bottomMargin - pages.height
        pages.contentY = Math.max(lowest, Math.min(wanted, Math.max(lowest, highest)))
    }
    // PgUp and PgDown on the pages: the view a screen up or down, and the cursor with it to the
    // text at the same place in the view.
    function screenStep(direction, select) {
        if (single) {
            stepPage(direction)
            return
        }
        if (myCarets.length === 0)
            return
        const c = myCaret(myCarets)
        const item = pages.itemAtIndex(c.page)
        if (!item)
            return
        const step = pages.height * 0.85
        const y = item.y + (c.top + c.height / 2) * item.pageScale + direction * step // qmllint disable missing-property
        // A screen on can end between two pages: then the page beyond the gap.
        const index = pages.pageAt(y, direction * (pages.spacing + 1))
        const target = index >= 0 ? pages.itemAtIndex(index) : null
        const lowest = pages.originY - pages.topMargin
        const highest = pages.originY + pages.contentHeight + pages.bottomMargin - pages.height
        pages.contentY = Math.max(lowest, Math.min(pages.contentY + direction * step, Math.max(lowest, highest)))
        if (!target)
            return
        const s = target.pageScale // qmllint disable missing-property
        const at = Math.max(0, Math.min(y - target.y, target.height)) / s // in the gap: the page's edge
        // A screen on can land on the same text shown again (a table's repeated header): then
        // the line after it, so that the cursor always moves.
        let found = Workspace.carets.positionAt(index, c.x, at)
        for (let line = 1; line <= 6 && found.path === editor.path && found.position === editor.cursorPosition; ++line)
            found = Workspace.carets.positionAt(index, c.x, at + direction * line * c.height * 1.2)
        if (found.path === editor.path)
            motion.moveTo(found.position, select, index)
    }
    // While the pages are the active side, they follow my cursor when it moves out of view
    // (by the keyboard, or as typing pushes it on), but not when only the pages changed.
    property string followedAt: ""
    function followCursor() {
        const mine = Workspace.carets.carets.filter(c => c.mine)
        if (side !== "page" || mine.length === 0)
            return
        const target = myCaret(mine)
        const at = target.page + ":" + target.top + ":" + target.x
        if (at === followedAt) // the same place: the pages are where the person put them
            return
        followedAt = at
        scrollTo(target, "edge")
    }
    Connections {
        target: Workspace.carets
        function onCaretsChanged() { preview.followCursor() }
    }
    // The dock grew: my cursor stays in view above it.
    function keepCursorClear() {
        const mine = Workspace.carets.carets.filter(c => c.mine)
        if (side === "page" && mine.length > 0 && !single) // one page at a time keeps its room
            scrollTo(myCaret(mine), "edge")
    }

    // For the app's tests (tests/app).
    readonly property alias pageList: pages
    readonly property alias pageMouseArea: pageMouse
    readonly property alias mathLens: lens
    readonly property alias linkCard: linkLens
    readonly property alias pageCards: cards
    readonly property alias pageDock: pageDock
    readonly property alias pageMenu: pageMenu
    readonly property alias pageHover: pageHover
    readonly property alias pageStrip: strip

    // Moving the cursor while the pages are active (Left, Right, Up, Down, Home, End).
    readonly property DrawingClicks drawing: DrawingClicks { editor: preview.editor }
    readonly property PageMotion motion: PageMotion {
        editor: preview.editor
        onCrossFile: (path, position) => preview.selectInSource(path, position, position)
    }

    PageLens {
        id: lens
        list: pages
        editor: preview.editor
        active: preview.side === "page"
        dock: pageDock.toolArea
        shown: pageDock.showing === "math"
        motion: preview.motion
        onToggleSide: preview.toggleSideRequested()
        onVerticalLeave: (direction, select) => preview.motion.vertical(direction, select)
    }
    LinkLens {
        id: linkLens
        list: pages
        editor: preview.editor
        active: preview.side === "page"
        dock: pageDock.toolArea
        dockShown: pageDock.showing === "link"
    }
    // The other cards at the cursor (calls, tables, references, figures, ...), and the markers
    // of calls that draw nothing (the steps' markers are the dock's SlideMap's).
    SpacerMarkers {
        id: markers
        editor: preview.editor
        active: preview.side === "page" && Workspace.previewing === ""
    }
    PageCards {
        id: cards
        list: pages
        editor: preview.editor
        active: preview.side === "page" && (preview.editor?.language.cards ?? false)
        markers: markers
        dock: pageDock.toolArea
        shown: pageDock.showing === "card"
        callIndex: pageDock.cardCall
        onToggleSide: preview.toggleSideRequested()
    }

    Rectangle {
        id: pastBanner
        visible: Workspace.previewing !== ""
        anchors.top: parent.top
        width: parent.width
        height: visible ? 34 : 0
        color: Theme.accentBg
        z: 2
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 8
            Icon { name: "history"; size: 15; color: Theme.accentText }
            UiText { text: "Showing " + Workspace.previewing.substring(0, 7); color: Theme.accentText; font.pixelSize: Theme.small; Layout.fillWidth: true }
            PButton { text: "Back to now"; variant: "ghost"; textColor: Theme.accentText; implicitHeight: 24; onClicked: Workspace.exitPreview() }
        }
    }

    PageStrip { id: strip; anchors.top: pastBanner.bottom; width: parent.width; height: implicitHeight; z: 2; preview: preview }
    StaleBadge { anchors.top: pages.top; anchors.right: pages.right; anchors.margins: 10; z: 2 }
    ListView {
        id: pages
        anchors.fill: parent
        anchors.topMargin: pastBanner.height + strip.height
        anchors.bottomMargin: pageDock.height
        clip: true
        // One page at a time: the others a screen away, out of sight (the dock's height left
        // out, or the pages after the first would move as it grows).
        spacing: preview.single ? height + pageDock.height : 16
        interactive: !preview.single
        // One page at a time: room to centre the first and the last as the others (the list
        // cannot go past its ends), so that every page shows in the same place.
        topMargin: preview.single ? height / 2 : 16
        bottomMargin: preview.single ? height / 2 : 16
        model: Workspace.pages
        cacheBuffer: 2000
        // Zoomed in past the view, the pages are wider than it: as wide as the widest (a page is
        // at most fitWidth × zoom), each centred, scrolled sideways (centred when the zoom changes).
        contentWidth: Math.max(width, preview.fitWidth * preview.zoom + 48)
        flickableDirection: Flickable.AutoFlickDirection
        onContentWidthChanged: contentX = originX + Math.max(0, (contentWidth - width) / 2)
        ScrollBar.vertical: ScrollBar { policy: preview.single ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded }
        // Wider than the view, the sideways bar stays shown (not only while scrolling).
        ScrollBar.horizontal: ScrollBar { objectName: "pagesScrollX"; policy: pages.contentWidth > pages.width + 1 ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded }

        // Which pages are on screen, so that they are drawn before those kept around them.
        function pageAt(y, step) {
            for (let i = 0; i < 2; ++i) {
                const index = indexAt(width / 2, y + i * step)
                if (index >= 0)
                    return index
            }
            return -1
        }
        function reportShown() {
            if (count === 0)
                return
            const first = pageAt(contentY, spacing + 1)
            const last = pageAt(contentY + height - 1, -(spacing + 1))
            Workspace.showingPages(first < 0 ? 0 : first, last < 0 ? count - 1 : last)
        }
        onContentYChanged: reportShown()
        onHeightChanged: reportShown()
        onCountChanged: { reportShown(); preview.keepShownPage() }

        delegate: Item {
            id: page
            required property int index
            required property real widthPt
            required property real heightPt
            required property string pageKey
            readonly property real pageScale: (preview.single ? Math.min(preview.fitWidth / widthPt, preview.fitHeight / heightPt)
                                                              : preview.fitWidth / widthPt) * preview.zoom
            property alias sheetItem: sheet
            // The space opened under display math for the source lens.
            readonly property real cutPx: lens.cutPt * pageScale + 4
            property real gap: lens.gapPage === index ? lens.gap : 0
            Behavior on gap { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            width: pages.contentWidth
            height: heightPt * pageScale + gap
            // A point given in from's coordinates, in points on this page (the gap taken out).
            function pagePoint(from, mx, my) {
                const p = sheet.mapFromItem(from, mx, my)
                const y = gap > 0 && p.y > cutPx ? Math.max(cutPx, p.y - gap) : p.y
                return Qt.point(p.x / pageScale, y / pageScale)
            }

            Rectangle {
                id: sheet
                anchors.horizontalCenter: parent.horizontalCenter
                width: page.widthPt * page.pageScale
                height: parent.height
                color: "white"
                border.width: 1
                border.color: Theme.border
                PageImage {
                    id: picture
                    x: 1
                    y: 1
                    width: sheet.width - 2
                    height: page.heightPt * page.pageScale - 2
                    // The key changes only when the page does, so others are not redrawn.
                    source: "image://pages/" + page.pageKey + "/" + page.index
                    readonly property int wantedWidth: Math.round(width * Screen.devicePixelRatio)
                    // While the pane is being resized or zoomed, the picture is stretched;
                    // it is drawn again at the new size once the size settles.
                    onWantedWidthChanged: pixelWidth > 0 ? settle.restart() : pixelWidth = wantedWidth
                    Component.onCompleted: pixelWidth = wantedWidth
                    Timer {
                        id: settle
                        interval: 150
                        onTriggered: picture.pixelWidth = picture.wantedWidth
                    }
                }
                // With a gap open, the page is drawn in two parts around it.
                ShaderEffectSource {
                    visible: page.gap > 0
                    hideSource: page.gap > 0
                    sourceItem: picture
                    x: 1
                    y: 1
                    width: picture.width
                    height: Math.max(1, page.cutPx - 1)
                    sourceRect: Qt.rect(0, 0, picture.width, height)
                }
                ShaderEffectSource {
                    visible: page.gap > 0
                    sourceItem: picture
                    x: 1
                    y: page.cutPx + page.gap
                    width: picture.width
                    height: Math.max(1, picture.height - page.cutPx + 1)
                    sourceRect: Qt.rect(0, page.cutPx - 1, picture.width, height)
                }
                // An equation with an error shows faded, as its last good version.
                Repeater {
                    model: lens.fadedAreas
                    delegate: Rectangle {
                        required property var modelData
                        visible: modelData.page === page.index
                        x: modelData.x * page.pageScale - 2
                        y: modelData.y * page.pageScale - 2
                        width: modelData.width * page.pageScale + 4
                        height: modelData.height * page.pageScale + 4
                        color: "white"
                        opacity: 0.55
                    }
                }
                PageMarks {
                    anchors.fill: parent
                    pageIndex: page.index
                    pageScale: page.pageScale
                    spacers: markers.places
                    slideMap: pageDock.slideMap
                    current: cards.isOpen && cards.call !== null ? cards.call.range.start : -1
                }
                PageErrors {
                    anchors.fill: parent
                    pageIndex: page.index
                    pageScale: page.pageScale
                    cursorPath: preview.editor.path
                    cursor: preview.editor.cursorPosition
                    pageActive: preview.side === "page"
                    quiet: preview.editor.cardsQuiet
                    docked: true
                    completionsOpen: preview.editor.completionsOpen
                    cutPx: page.cutPx
                    gap: page.gap
                    visible: Workspace.previewing === ""
                }
                PageFindMarks { anchors.fill: parent; pageItem: page; areas: preview.editor.findBar.finder.pageAreas; spellAreas: preview.editor.spelling.pageAreas }
                PageCursors {
                    id: carets
                    objectName: "pageCursors"
                    anchors.fill: parent
                    pageIndex: page.index
                    pageScale: page.pageScale
                    showMyName: preview.nameShown
                    pageActive: preview.side === "page"
                    hideMine: lens.isOpen && lens.stale
                    myPage: preview.myCopyPage
                    cutPx: page.cutPx
                    gap: page.gap
                    visible: Workspace.previewing === ""
                    Connections { target: preview; function onPulseCursor() { carets.pulse() } }
                }
            }
        }
    }

    PageContextMenu { id: pageMenu; editor: preview.editor; onSourceWanted: preview.sideRequested("source") }

    PageMouse {
        id: pageMouse
        anchors.fill: pages
        anchors.rightMargin: 12 // the scroll bars
        anchors.bottomMargin: pages.contentWidth > pages.width + 1 ? 12 : 0
        list: pages
        enabled: Workspace.previewing === ""
        lens: lens.isOpen ? lens.lensItem : linkLens.isOpen ? linkLens.cardItem : cards.isOpen ? cards.cardItem : null
        editor: preview.editor
        onPressedOnPage: preview.editor.forceEditorFocus()
        // The right button on the pages: outside the selection, the cursor goes there first; on a
        // misspelt word, its corrections as in the source.
        onContextRequested: (found, x, y, page) => {
            const editor = preview.editor
            const inside = found && found.path === editor.path && editor.hasSelection
                           && found.position >= editor.selectionStart && found.position <= editor.selectionEnd
            if (found && found.path === editor.path && !inside)
                preview.motion.moveTo(found.position, false, page) // on the copy clicked: the view stays
            preview.sideRequested("page")
            pageMenu.openAt(pageMouse, x, y, found && found.path === editor.path ? editor.spelling.wordAt(found.position) : null)
        }
        onClickedAt: (page, x, y, control) => {
            // A marker of a call that draws nothing: the cursor goes into the call.
            const marker = markers.hit(page, x, y)
            if (marker && !control) {
                preview.editor.setCursor(marker.start + 1)
            } else if ((control || !pageHover.cards.open(page, x, y)) // a mark's card, else the place
                       && (control || !preview.drawing.take(page, x, y))) { // or a drawing's call here
                preview.motion.clicked(page, x, y)
                Workspace.jumpFromClick(page, x, y)
            }
            preview.sideRequested(control ? "source" : "page")
        }
        onZoomed: steps => preview.zoomBy(steps)
        single: preview.single
        // Looking: the cursor stays. Back a page, its end shows (it may be taller than the view).
        onPageStep: direction => preview.showPage(preview.shownPage + direction, direction < 0)
        scrollInPage: dy => {
            const item = pages.itemAtIndex(preview.shownPage)
            return item !== null && preview.singleView.scroll(item, dy)
        }
        onUnitClicked: (path, position, unit) => {
            preview.selectUnitInSource(path, position, unit)
            preview.sideRequested("page")
        }
        onSelected: (path, anchor, position) => {
            preview.selectInSource(path, anchor, position)
            preview.sideRequested("page")
        }
    }

    // The paragraph's drag handle and the marks with cards, under the mouse.
    PageHover { id: pageHover; anchors.fill: pageMouse; mouse: pageMouse; list: pages; editor: preview.editor; preview: preview; visible: pageMouse.enabled }

    NoPages {
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 420)
        visible: pages.count === 0 && Workspace.isOpen
    }

    // Along the bottom: what the cursor is in and its tool, the page counter and the zoom.
    PageDock {
        id: pageDock
        objectName: "pageDock"
        onHeightChanged: Qt.callLater(preview.keepCursorClear)
        anchors.bottom: parent.bottom
        width: parent.width
        height: implicitHeight
        z: 3
        preview: preview
        editor: preview.editor
        lens: lens
        active: preview.side === "page" && Workspace.previewing === ""
    }
}
