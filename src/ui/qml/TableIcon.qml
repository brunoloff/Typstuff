pragma ComponentBehavior: Bound
import QtQuick
import Typstuff

// A small table drawn for the dock's table tools (the icon font has no such icons): a 3 × 3 grid
// with the row, column or cells a tool acts on filled, green where one is added, red where one
// goes, blue where cells merge, split or head the table.
Item {
    id: icon
    // rowAbove, rowBelow, rowDelete, colLeft, colRight, colDelete, mergeRight, mergeDown, split, header
    required property string tool
    property color ink: Theme.ink
    implicitWidth: 18
    implicitHeight: 16
    readonly property real cellW: width / 3
    readonly property real cellH: height / 3
    readonly property color tint: tool.endsWith("Delete") ? Theme.dangerText
                                  : tool === "rowAbove" || tool === "rowBelow" || tool === "colLeft" || tool === "colRight"
                                  ? Theme.successText : Theme.accent
    // The filled part, in cells: [column, row, columns, rows].
    readonly property var band: ({ rowAbove: [0, 0, 3, 1], rowBelow: [0, 2, 3, 1], rowDelete: [0, 1, 3, 1],
                                   colLeft: [0, 0, 1, 3], colRight: [2, 0, 1, 3], colDelete: [1, 0, 1, 3],
                                   mergeRight: [0, 1, 2, 1], mergeDown: [1, 0, 1, 2], split: [1, 1, 1, 1],
                                   header: [0, 0, 3, 1] })[tool] || [0, 0, 0, 0]
    Rectangle {
        x: icon.band[0] * icon.cellW
        y: icon.band[1] * icon.cellH
        width: icon.band[2] * icon.cellW
        height: icon.band[3] * icon.cellH
        color: icon.tint
        opacity: 0.45
    }
    Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1.2; border.color: icon.ink; radius: 1.5 }
    Repeater { // the inner lines, but across a merged pair
        model: [1, 2]
        delegate: Item {
            id: line
            required property int modelData
            anchors.fill: parent
            Rectangle { // between columns
                visible: !(icon.tool === "mergeRight" && line.modelData === 1)
                x: line.modelData * icon.cellW - 0.5; width: 1; height: icon.height; color: icon.ink; opacity: 0.6
            }
            Rectangle { // between rows
                visible: !(icon.tool === "mergeDown" && line.modelData === 1)
                y: line.modelData * icon.cellH - 0.5; height: 1; width: icon.width; color: icon.ink; opacity: 0.6
            }
        }
    }
}
