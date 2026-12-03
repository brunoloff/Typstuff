import QtQuick
import QtQuick.Templates as T
import Typstuff

// Typst's completions at the cursor: the label in mono and a short description (its first
// line), for a label first what a reference to it reads ("Equation 15", or "Citation" for a
// bibliography's key); a font's with a line set in it.
T.Popup {
    id: popup
    property int from: 0
    property var items: []
    property int askedAt: -1 // the cursor position the completions were asked for
    signal applied(int from, string apply)
    property real maxHeight: 264
    height: Math.min(view.contentHeight + 10, maxHeight)
    padding: 5
    focus: false
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside
    background: Rectangle { color: Theme.surface; radius: Theme.menuRadius; border.width: 1; border.color: Theme.borderStrong }

    property var allItems: []    // all Typst gave for where they were asked, before narrowing
    readonly property int fontKind: 8 // PT_COMPLETION_FONT
    // A label as it is matched: without a string's quotes ("Noto Sans" for a font), case aside.
    function key(label) { return label.replace(/^"/, "").replace(/"$/, "").toLowerCase() }
    // Whether the letters of typed come in order in text ("ntsm" in "noto sans mono").
    function inOrder(text, typed) {
        let i = 0
        for (const c of text)
            if (i < typed.length && c === typed[i])
                ++i
        return i === typed.length
    }
    // The completions for what is typed already (the text from where they apply to the cursor;
    // in a string, without its opening quote), case aside: those starting with it, then those
    // containing it ("mono" in "Noto Sans Mono"), then those with its letters in order, each
    // alphabetically; all of them, alphabetically, for nothing typed.
    function matching(all, typed) {
        const t = typed.replace(/^"/, "").toLowerCase()
        const sorted = all.slice().sort((a, b) => key(a.label).localeCompare(key(b.label)) || a.label.localeCompare(b.label))
        if (t === "")
            return sorted
        const starts = sorted.filter(i => key(i.label).startsWith(t))
        const contains = sorted.filter(i => !key(i.label).startsWith(t) && key(i.label).includes(t))
        const ordered = t.length < 2 ? [] : sorted.filter(i => !key(i.label).includes(t) && inOrder(key(i.label), t))
        return starts.concat(contains, ordered)
    }
    readonly property var families: Qt.fontFamilies()
    // Narrows the list to what is typed now; false (and nothing changed) when nothing matches.
    function narrow(typed) {
        const shown = matching(allItems, typed)
        if (shown.length === 0)
            return false
        items = shown
        view.currentIndex = 0
        return true
    }
    function move(step) { view.currentIndex = Math.max(0, Math.min(view.count - 1, view.currentIndex + step)) }
    function apply() {
        const item = items[view.currentIndex]
        close()
        if (item)
            applied(from, item.apply || item.label)
    }
    onOpened: view.currentIndex = 0

    contentItem: ListView {
        id: view
        clip: true
        model: popup.items
        highlightMoveDuration: 0
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool font: modelData.kind === popup.fontKind
            readonly property string family: popup.key(modelData.label) === "" ? "" : modelData.label.replace(/^"/, "").replace(/"$/, "")
            readonly property bool shown: font && popup.families.indexOf(family) >= 0
            width: ListView.view.width
            height: font ? 50 : 28
            radius: Theme.rowRadius
            color: ListView.isCurrentItem ? Theme.neutral : "transparent"
            UiText { id: label; x: 8; y: row.font ? 6 : (row.height - height) / 2; text: row.modelData.label; font.family: Theme.monoFont; font.pixelSize: Theme.small }
            UiText {
                anchors.left: label.right
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: label.verticalCenter
                // One line: some packages' descriptions run on for several.
                text: [row.modelData.reading, (row.modelData.detail || "").split("\n")[0]].filter(t => t).join(" · ")
                elide: Text.ElideRight
                maximumLineCount: 1
                wrapMode: Text.NoWrap
                color: Theme.faint
                font.pixelSize: Theme.small
            }
            // A font's own look: a line set in it (when this computer has it as a system font;
            // Typst's own fonts are only Typst's).
            Text {
                visible: row.font
                x: 8
                y: 25
                width: row.width - 16
                text: row.shown ? "The quick brown fox jumps · Aa Gg 0123" : "Typst's own font (no sample here)"
                elide: Text.ElideRight
                font.family: row.shown ? row.family : Theme.sansFont
                font.pixelSize: row.shown ? 16 : Theme.small
                font.italic: !row.shown
                color: row.shown ? Theme.ink : Theme.faint
            }
            TapHandler { onTapped: { view.currentIndex = row.index; popup.apply() } }
        }
    }
}
