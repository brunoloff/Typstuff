pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import PeerType
import "InsertTexts.js" as InsertTexts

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
        const table = InsertTexts.table(rows, columns)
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
        Grid {
            columns: grid.maxColumns
            spacing: 3
            Repeater {
                model: grid.maxRows * grid.maxColumns
                delegate: Rectangle {
                    id: cell
                    required property int index
                    readonly property int row: Math.floor(index / grid.maxColumns) + 1
                    readonly property int column: index % grid.maxColumns + 1
                    readonly property bool picked: row <= grid.rows && column <= grid.columns
                    width: 18
                    height: 18
                    radius: 3
                    color: picked ? Theme.accentBg : Theme.surface
                    border.width: 1
                    border.color: picked ? Theme.accent : Theme.borderStrong
                    HoverHandler { onHoveredChanged: if (hovered) grid.choose(cell.row, cell.column) }
                    TapHandler { onTapped: grid.insert() }
                }
            }
        }
        UiText {
            objectName: "tableSize"
            text: grid.rows + " × " + grid.columns + " table"
            color: Theme.muted
            font.pixelSize: Theme.small
        }
    }
}
