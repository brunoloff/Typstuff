import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff
import "Cards.js" as Cards
import "SlideText.js" as SlideText

// A footnote at its marker: its text, edited in place, wrapped (Enter applies it, Esc leaves it). On a
// slide with steps, a hint that its number changes from step to step (Typst numbers each copy
// of the slide's page; the deck's package, not typstuff, would have to keep it).
RowLayout {
    id: card
    required property var host
    required property var call
    readonly property var body: call.items.find(a => a.name === null && a.kind === "content block") || null
    // LaTeX's \footnote{…} holds its text as it is; Typst's [...] content is unescaped.
    readonly property bool latex: host.editor.language.id === "latex"
    readonly property string written: body ? (latex ? host.textOf(body.value) : Cards.uncontent(host.textOf(body.value))) : ""
    spacing: 6
    onWrittenChanged: if (!field.activeFocus) field.text = written

    function apply() {
        if (body && field.text !== written)
            host.applyEdit({ from: body.value.start, to: body.value.end, text: latex ? field.text : Cards.content(field.text) })
        host.done()
    }

    UiText { text: "Footnote"; color: Theme.muted; font.pixelSize: Theme.small; Layout.alignment: Qt.AlignTop; Layout.topMargin: 6 }
    // A long note wraps, the field growing to a few lines, then scrolling.
    PTextArea {
        id: field
        objectName: "footnoteField"
        Layout.fillWidth: true
        enabled: card.body !== null
        text: card.written
        placeholderText: "The footnote's text"
        Accessible.name: "Footnote text"
        onAccepted: card.apply()
        onEscaped: { text = card.written; card.host.done() }
        // Shown from its start until clicked into (a long note would show only its end).
        onTextChanged: if (!activeFocus) cursorPosition = 0
    }
    UiText {
        objectName: "footnoteStepsHint"
        visible: SlideText.animatedAt(card.host.editor.textRange(0, card.host.editor.length), card.call.range.start, card.host.editor.language.id)
        text: "Numbered again on each step"
        color: Theme.faint
        font.pixelSize: Theme.small
        ToolTip.visible: hintHover.hovered
        ToolTip.delay: 300
        ToolTip.text: "On a slide with steps, " + (card.latex ? "beamer" : "Typst") + " numbers this footnote on each step's page anew."
        HoverHandler { id: hintHover }
    }
}
