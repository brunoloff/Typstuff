import QtQuick
import QtQuick.Layouts
import Typstuff

// An AI request written in the text, on one line (docs/ai.md): a question or a conversation,
// what it asks last, where it is and its state. A click goes to it.
RowLayout {
    id: row
    required property var modelData
    signal chosen(string path, int position)
    spacing: 6
    Icon { name: row.modelData.kind === "conversation" ? "users" : "sparkles"; size: 14; color: Theme.muted }
    UiText {
        Layout.fillWidth: true
        // Its latest question (a thread's last but one part once answered).
        readonly property var parts: row.modelData.parts
        text: (parts[parts.length - 1 - (parts.length % 2 === 0 ? 1 : 0)] || "Not written yet").replace(/\s+/g, " ").slice(0, 200)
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
        text: ({ "new": "not sent", "working": "working…", "answered": "answered" })[row.modelData.status] || ""
        color: row.modelData.status === "answered" ? Theme.successText : Theme.faint
        font.pixelSize: Theme.small
    }
}
