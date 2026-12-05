pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Typstuff
import "InsertTexts.js" as InsertTexts
import "LatexInserts.js" as LatexInserts

// The toolbar's table tool: a grid of cells under its button; the mouse (or the arrows) picks
// how many rows and columns, a click (or Enter) inserts a table of that size, the cursor in its
// first cell, Tab to the next (InsertTexts.table).
T.Popup {
    id: grid
    objectName: "tableGrid"
    required property var editor // EditorPane
    readonly property int maxRows: 8
    readonly property int maxColumns: 8
    property int rows: 2
    property int columns: 2

    function openFor() {
        rows = 2
        columns = 2
        open()
    }
    function choose(r, c) {
        rows = Math.max(1, Math.min(maxRows, r))
        columns = Math.max(1, Math.min(maxColumns, c))
    }
    function insert() {
        const table = editor.language.id === "latex" ? LatexInserts.table(rows, columns) : InsertTexts.table(rows, columns)
        close()
        editor.insertBlock(table.text, table.cursor, table.stops)
    }

    y: parent ? parent.height + 6 : 0
    padding: 10
    // A template popup has no size of its own: without one its card was not drawn (the grid
    // see-through over the text).
    implicitWidth: contentItem.implicitWidth + leftPadding + rightPadding
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
    focus: true
    closePolicy: T.Popup.CloseOnPressOutside | T.Popup.CloseOnEscape
    background: Card { border.color: Theme.borderStrong }
    onClosed: editor.forceEditorFocus()

    contentItem: ColumnLayout {
        spacing: 6
        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Left || event.key === Qt.Key_Right)
                grid.choose(grid.rows, grid.columns + (event.key === Qt.Key_Right ? 1 : -1))
            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down)
                grid.choose(grid.rows + (event.key === Qt.Key_Down ? 1 : -1), grid.columns)
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                grid.insert()
            else
                return
            event.accepted = true
        }
        // The cells, with the column numbers along the top edge and the rows' down the left,
        // the picked ones marked; a cell of 22 pixels is easy to hit.
        Grid {
            columns: grid.maxColumns + 1
            spacing: 3
            Repeater {
                model: (grid.maxRows + 1) * (grid.maxColumns + 1)
                delegate: Rectangle {
                    id: cell
                    required property int index
                    readonly property int row: Math.floor(index / (grid.maxColumns + 1))
                    readonly property int column: index % (grid.maxColumns + 1)
                    readonly property bool edge: row === 0 || column === 0
                    readonly property bool picked: row <= grid.rows && column <= grid.columns
                    width: column === 0 ? 14 : 22
                    height: row === 0 ? 14 : 22
                    radius: 3
                    color: edge ? "transparent" : picked ? Theme.accentBg : Theme.surface
                    border.width: edge ? 0 : 1
                    border.color: picked ? Theme.accent : Theme.borderStrong
                    UiText {
                        anchors.centerIn: parent
                        visible: cell.edge && cell.row + cell.column > 0
                        text: cell.row + cell.column // the one that is not 0
                        color: cell.picked ? Theme.accentText : Theme.faint
                        font.pixelSize: Theme.small - 1
                    }
                    HoverHandler { enabled: !cell.edge; onHoveredChanged: if (hovered) grid.choose(cell.row, cell.column) }
                    TapHandler { enabled: !cell.edge; onTapped: grid.insert() }
                }
            }
        }
        // Columns first, as a table's are given (`columns: 3`), each word spelt out: "4 × 3"
        // read either way.
        UiText {
            objectName: "tableSize"
            text: grid.columns + (grid.columns === 1 ? " column" : " columns") + " × "
                  + grid.rows + (grid.rows === 1 ? " row" : " rows")
            color: Theme.muted
            font.pixelSize: Theme.small
        }
    }
}
