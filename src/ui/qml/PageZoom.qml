import QtQuick

// The pages' zoom (the preview's zoom property): Ctrl+plus, Ctrl+minus and Ctrl+wheel with the
// pages active, the buttons under them, and the zoom menu's Fit width and Fit page. Whole steps
// (the buttons, Ctrl+plus/minus, a mouse wheel's notch) go through these levels, the same each
// way; a touchpad's fractions of a step zoom smoothly.
QtObject {
    id: zoomer
    required property var preview // PreviewPane
    readonly property real lowest: 0.25
    readonly property real highest: 4
    readonly property var levels: [0.25, 0.33, 0.5, 0.67, 0.75, 0.8, 0.9, 1, 1.1, 1.25, 1.5, 1.75, 2, 2.5, 3, 4]

    function clamped(z) { return Math.max(lowest, Math.min(highest, z)) }
    function by(steps) {
        if (!Number.isInteger(steps)) {
            preview.zoom = clamped(preview.zoom * Math.pow(1.1, steps))
            return
        }
        let z = preview.zoom
        for (let i = 0; i < Math.abs(steps); ++i)
            z = steps > 0 ? (levels.find(l => l > z + 0.001) ?? highest)
                          : (levels.slice().reverse().find(l => l < z - 0.001) ?? lowest)
        preview.zoom = z
    }

    // The page the fits are for: the one shown (one page at a time), else the one in the middle
    // of the view; null when there are no pages.
    function pageInView() {
        const list = preview.pageList
        const index = preview.single ? preview.shownPage
                                     : list.indexAt(list.width / 2, list.contentY + list.height / 2)
        return list.itemAtIndex(Math.max(0, index))
    }
    // At 100% a page fits the width (continuous pages) or the whole view (one page at a time).
    // Fit width: the page as wide as the view; Fit page: all of it in view.
    function fit(how) {
        const page = pageInView()
        if (!page)
            return
        const byWidth = preview.fitWidth / page.widthPt
        const byHeight = (preview.single ? preview.fitHeight : preview.pageList.height - 32) / page.heightPt
        const atOne = preview.single ? Math.min(byWidth, byHeight) : byWidth
        preview.zoom = clamped((how === "width" ? byWidth : Math.min(byWidth, byHeight)) / atOne)
    }
}
