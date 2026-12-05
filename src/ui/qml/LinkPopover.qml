import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Typstuff
import "InsertTexts.js" as InsertTexts
import "LatexInserts.js" as LatexInserts

// The toolbar's link tool: under its button, the address and the text to show (the selection,
// or an address selected goes in the address), Tab between them, Enter writing the link in place
// of the selection (InsertTexts.link), Esc leaving the text as it was.
T.Popup {
    id: popover
    objectName: "linkPopover"
    required property var editor // EditorPane
    property int from: 0 // the selection the link replaces
    property int to: 0

    function openFor() {
        from = editor.selectionStart
        to = editor.selectionEnd
        const selected = editor.textRange(from, to)
        const isAddress = /^(https?:\/\/|www\.)\S+$/.test(selected.trim())
        address.text = isAddress ? selected.trim() : ""
        shown.text = isAddress ? "" : selected
        open()
        address.forceActiveFocus()
    }
    function insert() {
        const latex = editor.language.id === "latex"
        const link = latex ? LatexInserts.link(address.text, shown.text) : InsertTexts.link(address.text, shown.text)
        if (!link)
            return
        close()
        // LaTeX's needs hyperref: loaded first, before the body (the selection moves on).
        const loaded = latex ? LatexInserts.preambleEdit(editor.textRange(0, editor.length), link.preamble) : null
        const shift = loaded && loaded.at <= from ? loaded.text.length : 0
        if (loaded)
            editor.replaceRange(loaded.at, loaded.at, loaded.text)
        editor.select(from + shift, to + shift)
        editor.insertAt(link.text, link.cursor)
    }

    y: parent ? parent.height + 6 : 0
    width: 320
    padding: 12
    // A template popup has no height of its own: without one its card was not drawn (the
    // fields see-through over the text, their rows crushed).
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
    focus: true
    closePolicy: T.Popup.CloseOnPressOutside | T.Popup.CloseOnEscape
    background: Card { border.color: Theme.borderStrong }
    onClosed: editor.forceEditorFocus()

    contentItem: GridLayout {
        columns: 2
        columnSpacing: 8
        rowSpacing: 6
        UiText { text: "Address"; color: Theme.muted; font.pixelSize: Theme.small }
        PTextField {
            id: address
            objectName: "linkAddress"
            Layout.fillWidth: true
            implicitHeight: 28
            placeholderText: "https://… or <label>"
            KeyNavigation.tab: shown
            KeyNavigation.backtab: shown
            Keys.onReturnPressed: popover.insert()
            Keys.onEnterPressed: popover.insert()
        }
        UiText { text: "Text"; color: Theme.muted; font.pixelSize: Theme.small }
        PTextField {
            id: shown
            objectName: "linkText"
            Layout.fillWidth: true
            implicitHeight: 28
            placeholderText: "The address itself"
            KeyNavigation.backtab: address
            KeyNavigation.tab: address
            Keys.onReturnPressed: popover.insert()
            Keys.onEnterPressed: popover.insert()
        }
        PButton {
            objectName: "linkInsert"
            Layout.columnSpan: 2
            Layout.alignment: Qt.AlignRight
            text: "Insert link"
            enabled: address.text.trim() !== ""
            onClicked: popover.insert()
        }
    }
}
