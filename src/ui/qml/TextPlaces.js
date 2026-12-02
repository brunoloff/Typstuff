.pragma library

// Where a position of a text area is, for the marks drawn over the source (misspelt words, find
// matches, the bracket pair, errors, others' cursors...): positionToRectangle alone is read once,
// so a mark bound to it stayed where the text was before the lines were wrapped anew (a wider
// side panel, the font size). Reading the area's size and its content's here makes a binding
// that calls this follow each new layout.
function rectOf(area, position) {
    void (area.width + area.contentWidth + area.contentHeight) // what a new layout changes
    return area.positionToRectangle(position)
}
