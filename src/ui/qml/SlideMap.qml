import QtQuick
import Typstuff
import "SlideText.js" as SlideText
import "SlideCount.js" as SlideCount

// What the pages show of the deck in the open file, as last compiled: on which pages each slide
// shows (one per step: where its text is), and where its steps start (#pause, #uncover, #only).
// For the counter ("Slide 5 of 7 · step 2 of 4"), for going from slide to slide past the steps
// (Ctrl+PgDown, Ctrl+PgUp, from either side) and stepping with the arrows under the pages, and
// for the steps' markers in the pages' margin.
QtObject {
    id: map
    required property var editor  // EditorPane
    required property var preview // PreviewPane
    // [{start, end, pages}] the slides that show, each with its pages in order.
    property var slides: []
    // The text the slides were found in: after an edit, until the next compile, their places
    // are those of this text, not the editor's.
    property string source: ""
    // [{page, x, y, number, numbers, label}] in points: where steps start showing, those at
    // one height made one marker (SlideText.mergedMarks); and for a slide with steps past its
    // pages, which never show, one more marker, with `past` (stepsPast); in a typslides deck one
    // with what its `subslides:` should be (`offer`, `slide` its start; `extra` the pages too many).
    property var stepPlaces: []
    readonly property SlideCommands commands: SlideCommands { editor: map.editor }
    readonly property real nearPt: 9 // closer than a line of text

    function refresh() {
        const path = editor.path
        const t = editor.language.slides && Workspace.previewing === "" ? editor.textRange(0, editor.length) : ""
        const places = [], past = []
        const beamer = editor.language.id === "latex"
        // Each slide as read (its name tells typslides' counted kinds), with its pages.
        const all = SlideText.slides(t, editor.language.id).map(s => Object.assign({}, s, { pages: pagesOf(path, s) }))
        if (beamer)
            filledGaps(all)
        // A frame that allows frame breaks makes a frame of each page it breaks onto.
        const shown = []
        for (const s of all) {
            if (beamer && s.breaks && s.pages.length > 1)
                for (const p of s.pages)
                    shown.push(Object.assign({}, s, { pages: [p] }))
            else
                shown.push(s)
        }
        for (const s of shown) {
            const pages = s.pages
            const steps = SlideText.steps(t, s, editor.language.id)
            const missing = stepsPast(steps, pages)
            for (const step of steps) {
                // Beamer's: on the frame's page for that step, its overlays' text being laid out
                // (hidden) on the steps before it too; else where its text first shows.
                const page = beamer ? pages[step.number - 1] : undefined
                const caret = page !== undefined ? Workspace.carets.caretNear(path, step.shown, page)
                                                 : Workspace.carets.caretAt(path, step.shown)
                if (caret.page !== undefined && (!missing || step.number <= pages.length))
                    places.push({ page: caret.page, x: 2, y: caret.top, number: step.number })
            }
            const marked = offered(t, s, pages, missing)
            if (marked)
                past.push(marked)
        }
        source = t
        slides = shown.filter(s => s.pages.length > 0).map(s => ({ start: s.start, end: s.end, pages: s.pages }))
        stepPlaces = SlideText.mergedMarks(places, nearPt).concat(past)
    }
    // The pages showing a slide's text, in order.
    function pagesOf(path, slide) {
        const pages = []
        for (const a of Workspace.carets.areasOf(path, slide.start, slide.end))
            if (pages.indexOf(a.page) < 0)
                pages.push(a.page)
        return pages.sort((a, b) => a - b)
    }
    // Beamer's: a frame no page shows text of (a title page: its words are the preamble's) takes
    // the pages between its neighbours' that none of them shows: all of them for one such frame,
    // one each for as many frames as pages. (An empty Typst slide shows nothing yet.)
    function filledGaps(all) {
        for (let i = 0; i < all.length; ++i) {
            if (all[i].pages.length > 0)
                continue
            let j = i
            while (j < all.length && all[j].pages.length === 0)
                ++j
            const from = i > 0 ? all[i - 1].pages[all[i - 1].pages.length - 1] + 1 : 0
            const to = j < all.length ? all[j].pages[0] : -1
            const gap = to < 0 ? [] : Array.from({ length: Math.max(0, to - from) }, (_, k) => from + k)
            if (j - i === 1 && gap.length > 0)
                all[i].pages = gap
            else if (gap.length === j - i)
                for (let k = i; k < j; ++k)
                    all[k].pages = [gap[k - i]]
            i = j
        }
    }
    // The steps a slide asks for past its pages (as compiled without errors), which never show:
    // typslides counts a slide's steps from its #pause lines and the #uncover and #only at its
    // top level, not those inside another #uncover or #only (`subslides:` on the slide sets the
    // count). One marker at the top of its last page, {..., past: its count}; null when none.
    function stepsPast(steps, pages) {
        const numbers = steps.map(x => x.number).filter(n => n > pages.length)
        if (pages.length === 0 || numbers.length === 0 || Workspace.errorCount > 0)
            return null
        const mark = SlideText.mergedMarks(numbers.map(n => ({ page: pages[pages.length - 1], x: 2, y: 0, number: n })), nearPt)[0]
        mark.past = pages.length
        return mark
    }
    // A typslides slide's offer to show every step and no page more (SlideCount.offer): on its
    // steps past its pages, else on a mark of its own at the top of its last page ("+2": the
    // pages that repeat its last step). The steps past its pages when it has none.
    function offered(t, slide, pages, missing) {
        const offer = pages.length > 0 && Workspace.errorCount === 0 ? SlideCount.offer(t, slide) : null
        if (!offer)
            return missing
        const mark = missing ?? { page: pages[pages.length - 1], x: 2, y: 0, number: offer.count, numbers: [offer.count] }
        if (!missing && offer.now !== null && offer.now > offer.count) {
            mark.extra = offer.now - offer.count
            mark.label = "+" + mark.extra
        } else if (!missing) {
            mark.past = pages.length
            mark.label = String(offer.count)
        }
        mark.offer = offer
        mark.slide = slide.start
        return mark
    }
    // Where a page is in the deck: {slide, slides, step, steps} counted from 1, or null.
    function placeOf(page) {
        const i = slides.findIndex(s => s.pages.indexOf(page) >= 0)
        return i < 0 ? null : { slide: i + 1, slides: slides.length,
                                step: slides[i].pages.indexOf(page) + 1, steps: slides[i].pages.length }
    }
    // The first page of slide number n (from 1), or -1.
    function firstPage(n) { return n >= 1 && n <= slides.length ? slides[n - 1].pages[0] : -1 }
    // The first page of the slide after (1) or before (-1) the one page is on, or -1.
    function pageFrom(page, direction) {
        const here = slides.findIndex(s => s.pages.indexOf(page) >= 0)
        if (here >= 0)
            return firstPage(here + 1 + direction)
        const firsts = slides.map(s => s.pages[0]).filter(p => direction > 0 ? p > page : p < page)
        return firsts.length === 0 ? -1 : direction > 0 ? firsts[0] : firsts[firsts.length - 1]
    }
    // The slide (an index into slides) `direction` slides from the cursor's; from between two
    // slides, the one next to it that way.
    function slideFromCursor(direction) {
        const c = editor.cursorPosition
        const here = slides.findIndex(s => s.start <= c && c <= s.end)
        if (here >= 0)
            return here + direction
        const ways = slides.map((s, i) => direction > 0 ? (s.start > c ? i : -1) : (s.end < c ? i : -1)).filter(i => i >= 0)
        return ways.length === 0 ? -1 : direction > 0 ? ways[0] : ways[ways.length - 1]
    }
    // The next (1) or the previous (-1) slide shown, past the steps: on the pages from the one
    // shown (my cursor's, when in view), from the source (or the outline) from the cursor's. The cursor goes to its first
    // text, as PgDown takes it to the next page's.
    function go(direction) {
        const fromPages = preview.side === "page"
        const page = preview.single ? preview.shownPage : pageInView()
        const target = fromPages ? pageFrom(Math.max(0, page), direction) : firstPage(slideFromCursor(direction) + 1)
        if (target < 0)
            return
        if (preview.single) {
            preview.stepPage(target - preview.shownPage, !fromPages)
            return
        }
        showAtTop(target)
        cursorTo(target) // from the pages too: the caret on the slide shown, as one page at a time
    }
    // Continuous pages: the page my cursor is on when it is in view, else the one in the middle.
    function pageInView() {
        const list = preview.pageList
        const mine = preview.myCarets.length > 0 ? preview.myCaret(preview.myCarets) : null
        return mine && preview.inView(mine, 0) ? mine.page : list.indexAt(list.width / 2, list.contentY + list.height / 2)
    }
    // Continuous pages: a page shown from its top, the gap between pages above it as above the
    // first (not flush with the view's edge).
    function showAtTop(page) {
        const list = preview.pageList
        list.positionViewAtIndex(page, ListView.Beginning)
        list.contentY = Math.max(list.originY - list.topMargin, list.contentY - list.spacing)
    }
    // The cursor to a page's first text.
    function cursorTo(page) {
        const found = Workspace.carets.positionAt(page, 0, 0)
        if (found.path === editor.path)
            preview.motion.moveTo(found.position, false, page)
    }
    // A page on or back by the arrows under the pages: within the steps of the cursor's slide
    // the cursor stays; another slide shown takes it to its first text, so that the counter, the
    // outline and the cursor agree.
    function look(direction) {
        preview.showPage(preview.shownPage + direction)
        const s = slides.find(x => x.pages.indexOf(preview.shownPage) >= 0)
        if (s && (editor.cursorPosition < s.start || editor.cursorPosition > s.end))
            cursorTo(preview.shownPage)
    }

    readonly property Connections compiles: Connections {
        target: Workspace
        function onCompiled() { map.timer.restart() }
        function onPreviewingChanged() { map.timer.restart() }
    }
    readonly property Connections files: Connections {
        target: map.editor
        function onPathChanged() { map.timer.restart() }
    }
    readonly property Timer timer: Timer { interval: 150; onTriggered: map.refresh() }
}
