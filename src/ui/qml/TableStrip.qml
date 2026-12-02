pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Templates as T
import PeerType
import "Tables.js" as Tables

// The table tool strip, while the cursor is in a table: rows and columns in or out, merged
// cells (colspan and rowspan) and split again, the header row, and each column's width. The
// table is written again one row a line, the cursor kept in its cell.
ColumnLayout {
    id: strip
    required property var host
    required property var info
    required property int cursor
    readonly property var table: info.calls.find(c => c.name === "table")
    readonly property var model: Tables.read(table, (a, b) => host.textOf({ start: a, end: b }))
    readonly property var cell: Tables.cellAt(model, cursor)
    spacing: 6

    // The leading spaces of the line the table starts on.
    function indent() { return Tables.indentAt((a, b) => host.textOf({ start: a, end: b }), table.range.start) }
    // Runs an edit of the table's model (op(model, cell) gives null when it does not apply).
    function run(op) {
        const m = Tables.read(table, (a, b) => host.textOf({ start: a, end: b }))
        const c = cell ? Tables.cellAt(m, cursor) : null
        if (op(m, c) === null) {
            host.done()
            return
        }
        const from = table.callee.start
        const written = Tables.write(m, m.focus || c, indent()) // a new row: the cursor in it
        host.applyEdit({ from, to: table.range.end, text: written.text })
        host.setCursor(from + written.focus)
        host.done()
    }

    // An icon button (a small table showing what it acts on), its tip above it, clear of the
    // other buttons.
    component Tool: T.AbstractButton {
        id: tool
        required property string shape // the TableIcon drawn
        property string tip
        objectName: "tableTool:" + shape
        implicitWidth: 28
        implicitHeight: 26
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        opacity: enabled ? 1 : 0.32
        Accessible.name: tip
        background: Rectangle {
            radius: 6
            color: tool.checked ? Theme.accentBg : tool.down ? Theme.neutral : tool.hovered ? Theme.hover : "transparent"
        }
        contentItem: Item { TableIcon { anchors.centerIn: parent; tool: tool.shape } }
        ToolTip {
            objectName: "tableToolTip"
            visible: tool.hovered
            delay: 500
            text: tool.tip
            y: -height - 4
        }
    }
    component Group: UiText { color: Theme.faint; font.pixelSize: Theme.caption; topPadding: 6; bottomPadding: 6; leftPadding: 6 }
    Flow {
        Layout.fillWidth: true
        spacing: 2
        Group { text: "Rows"; leftPadding: 0 }
        Tool { shape: "rowAbove"; tip: "Insert a row above"; enabled: strip.cell !== null; onClicked: strip.run((m, c) => Tables.insertRow(m, c, false)) }
        Tool { shape: "rowBelow"; tip: "Insert a row below"; enabled: strip.cell !== null; onClicked: strip.run((m, c) => Tables.insertRow(m, c, true)) }
        Tool { shape: "rowDelete"; tip: "Delete this row"; enabled: strip.cell !== null; onClicked: strip.run((m, c) => Tables.deleteRow(m, c)) }
        Group { text: "Columns" }
        Tool { shape: "colLeft"; tip: "Insert a column to the left"; enabled: strip.cell !== null; onClicked: strip.run((m, c) => Tables.insertColumn(m, c, false)) }
        Tool { shape: "colRight"; tip: "Insert a column to the right"; enabled: strip.cell !== null; onClicked: strip.run((m, c) => Tables.insertColumn(m, c, true)) }
        Tool { shape: "colDelete"; tip: "Delete this column"; enabled: strip.cell !== null && strip.model.widths.length > 1; onClicked: strip.run((m, c) => Tables.deleteColumn(m, c)) }
        Group { text: "Cells" }
        Tool { shape: "mergeRight"; tip: "Merge with the cell to the right"; enabled: strip.cell !== null; onClicked: strip.run((m, c) => Tables.merge(m, c, "right")) }
        Tool { shape: "mergeDown"; tip: "Merge with the cell below"; enabled: strip.cell !== null; onClicked: strip.run((m, c) => Tables.merge(m, c, "down")) }
        Tool { shape: "split"; tip: "Split the merged cell"; enabled: strip.cell !== null && (strip.cell.colspan > 1 || strip.cell.rowspan > 1); onClicked: strip.run((m, c) => Tables.split(m, c)) }
        Tool {
            shape: "header"
            tip: "The first row as the table's header, repeated on each page"
            checkable: true
            checked: strip.model.entries.some(e => e.header)
            onClicked: strip.run(m => Tables.toggleHeader(m))
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        UiText { text: "Widths"; color: Theme.muted; font.pixelSize: Theme.small; Layout.preferredWidth: 48 }
        Repeater {
            model: strip.model.widths
            delegate: PTextField {
                id: width
                required property string modelData
                required property int index
                Layout.fillWidth: true
                implicitHeight: 26
                mono: true
                text: modelData
                horizontalAlignment: TextInput.AlignHCenter
                Accessible.name: "Width of column " + (index + 1)
                Keys.onEscapePressed: strip.host.done()
                onAccepted: {
                    const widths = strip.model.widths.slice()
                    widths[index] = text
                    strip.run(m => Tables.setWidths(m, widths))
                }
            }
        }
    }
}
