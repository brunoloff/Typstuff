import QtQuick

// One page at a time (View → Single page): where the list stands to show a page. A page that
// fits the view is centred in it (a dock's tool, opening, goes over its foot); one taller than
// the view (zoomed in) shows from its top, or from its bottom when coming back to it, and
// scrolls within itself, down to the dock, before the next is shown.
QtObject {
    id: view
    required property ListView list
    // The height a page fits in: the list's with only the dock's bar under it, so that a page
    // stays where it is as the dock grows.
    required property real height
    readonly property real margin: 16

    // The range of the list's contentY that shows a page item: one place when the page fits.
    function range(item) {
        if (item.height + 2 * margin <= height) {
            const centred = item.y + item.height / 2 - height / 2
            return { lowest: centred, highest: centred }
        }
        const lowest = item.y - margin
        return { lowest: lowest, highest: Math.max(lowest, item.y + item.height + margin - list.height) }
    }
    function clamp(y, r) {
        return Math.max(r.lowest, Math.min(y, r.highest))
    }
    // Shows a page item: from its top, or its bottom (fromEnd), or with a place on it (y in the
    // item, from its top) a third of the way down.
    function place(item, fromEnd, y) {
        const r = range(item)
        const wanted = y !== undefined ? clamp(item.y + y - list.height / 3, r) : fromEnd ? r.highest : r.lowest
        if (Math.abs(list.contentY - wanted) > 1)
            list.contentY = wanted
    }
    // The wheel by dy pixels (down the page when positive) within a page taller than the view;
    // false when it fits, or is already at that end (then the wheel turns the page).
    function scroll(item, dy) {
        const r = range(item)
        if (r.highest - r.lowest < 1 || (dy > 0 && list.contentY >= r.highest - 1)
                || (dy < 0 && list.contentY <= r.lowest + 1))
            return false
        list.contentY = clamp(list.contentY + dy, r)
        return true
    }
    // A place on the page shown (top and bottom in the item) brought just inside the view.
    function reveal(item, top, bottom) {
        const edge = 32
        let wanted = list.contentY
        if (item.y + top < list.contentY + edge)
            wanted = item.y + top - edge
        else if (item.y + bottom > list.contentY + list.height - edge)
            wanted = item.y + bottom - list.height + edge
        const y = clamp(wanted, range(item))
        if (Math.abs(list.contentY - y) > 1)
            list.contentY = y
    }
}
