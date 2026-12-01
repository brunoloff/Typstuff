import QtQuick
import QtQuick.Layouts
import PeerType

// An AI request written in the text, on one line (docs/ai.md): fill-in or question, what it
// asks, where it is and its state. A click goes to it.
RowLayout {
    id: row
    required property var modelData
    signal chosen(string path, int position)
    spacing: 6
    Icon { name: row.modelData.kind === "fill" ? "pencil" : "help"; size: 14; color: Theme.muted }
    UiText {
        Layout.fillWidth: true
        text: row.modelData.parts[0].replace(/\s+/g, " ").slice(0, 200)
        maximumLineCount: 1
        font.pixelSize: Theme.small
        TapHandler { onTapped: row.chosen(row.modelData.path, row.modelData.start) }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }
    UiText {
        text: row.modelData.path.slice(row.modelData.path.lastIndexOf("/") + 1) + ":" + row.modelData.line
        color: Theme.faint
        font.pixelSize: Theme.small
    }
    UiText {
        text: ({ "new": "not sent", "working": "working…", "proposed": "proposal ready", "answered": "answered" })[row.modelData.status] || ""
        color: row.modelData.status === "proposed" || row.modelData.status === "answered" ? Theme.successText : Theme.faint
        font.pixelSize: Theme.small
    }
}
