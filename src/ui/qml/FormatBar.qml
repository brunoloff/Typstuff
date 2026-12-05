import QtQuick
import QtQuick.Templates as T
import Typstuff
import "SlideText.js" as SlideText

// The formatting toolbar under the top bar: the paragraph's style, then text styles, lists,
// math and what can be inserted (and the Insert menu, an article's parts: Inserts.qml), then the
// AI assistant's requests. Each button shows whether its style is on where the cursor
// is, and fades where it does not apply (in code, say, or in math, where only math's own
// buttons work). It edits the source, whichever side is active.
Rectangle {
    id: bar
    objectName: "formatBar"
    required property var editor // EditorPane
    signal figureRequested()
    readonly property Inserts inserts: Inserts { editor: bar.editor; bibDialog: bibDialog }

    readonly property var s: editor.styles
    readonly property string mode: s.mode !== undefined ? s.mode : "markup"
    // Formatting is for the languages that have a format bar; a .bib or other text file has none.
    readonly property bool markup: mode === "markup" && editor.language.formatBar
    // Why the buttons are greyed where the cursor is (a tip over each says so), or "".
    readonly property string greyedBecause: markup ? "" : !editor.language.formatBar ? "formatting is for Typst files"
                                          : mode === "math" ? "not available inside math"
                                          : mode === "raw" ? "formatting is for text; the cursor is in raw text"
                                          : "formatting is for text; the cursor is in code"
    readonly property string paragraphStyle: s.heading > 0 ? "Heading " + s.heading
                                           : s.list === 1 ? "Bullet list"
                                           : s.list === 2 ? "Numbered list"
                                           : s.quote ? "Quote" : "Body text"

    // A list command; the first time it makes a list of a paragraph, a hint says how Enter splits
    // an item (ListHint).
    function list(command) {
        const wasList = s.list > 0
        editor.format(command)
        listHint.offer(wasList)
    }
    // Whether the cursor is in a slide with steps (asked only for the footnote button's tip).
    function animated() { return SlideText.animatedAt(editor.textRange(0, editor.length), editor.cursorPosition, editor.language.id) }

    implicitHeight: 40
    color: Theme.surface
    clip: true // in a narrow window, the last buttons are cut off rather than overlapping

    component Separator: Item {
        width: 9
        height: 28
        Rectangle { anchors.centerIn: parent; width: 1; height: 18; color: Theme.border }
    }

    HoverHandler { id: barHover }
    GreyedTip { objectName: "greyedTip"; host: bar; hover: barHover; row: buttons; reason: bar.greyedBecause }
    Row {
        id: buttons
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        // The paragraph's style, as a menu of the styles a paragraph can have.
        T.AbstractButton {
            id: styleButton
            width: 138
            height: 28
            enabled: bar.markup
            focusPolicy: Qt.TabFocus // as the buttons (FormatButton)
            hoverEnabled: true
            opacity: enabled ? 1 : 0.32
            onClicked: styleMenu.popup(styleButton, 0, height + 4)
            background: Rectangle {
                radius: 6
                color: styleMenu.visible || styleButton.down ? Theme.neutral
                     : styleButton.hovered ? Theme.hover : "transparent"
                border.width: styleButton.visualFocus ? 2 : 1
                border.color: styleButton.visualFocus ? Theme.accent : Theme.border
            }
            contentItem: Item {
                UiText {
                    x: 10
                    width: parent.width - 34
                    anchors.verticalCenter: parent.verticalCenter
                    text: bar.paragraphStyle
                    elide: Text.ElideRight
                }
                Icon {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    name: "chevronDown"
                    size: 14
                    color: Theme.muted
                }
            }
        }
        Separator {}
        FormatButton { iconName: "bold"; on: bar.s.bold === true; enabled: bar.markup; tip: "Bold (Ctrl+B)"; onClicked: bar.editor.format("bold") }
        FormatButton { iconName: "italic"; on: bar.s.italic === true; enabled: bar.markup; tip: "Italic (Ctrl+I)"; onClicked: bar.editor.format("italic") }
        FormatButton { iconName: "underline"; on: bar.s.underline === true; enabled: bar.markup; tip: "Underline (Ctrl+U)"; onClicked: bar.editor.format("underline") }
        FormatButton { objectName: "strikeButton"; iconName: "strikethrough"; on: bar.s.strike === true; enabled: bar.markup; tip: "Strikethrough (Ctrl+Shift+X)"; onClicked: bar.editor.format("strike") }
        Separator {}
        FormatButton { iconName: "code"; on: bar.s.code === true; enabled: bar.markup || bar.mode === "raw" && bar.s.code; tip: "Code (Ctrl+Shift+C)"; onClicked: bar.editor.format("code") }
        FormatButton { iconName: "highlight"; on: bar.s.highlight === true; enabled: bar.markup; tip: "Highlight"; onClicked: bar.editor.format("highlight") }
        FormatButton { iconName: "superscript"; on: bar.s.superscript === true; enabled: bar.markup; tip: "Superscript"; onClicked: bar.editor.format("superscript") }
        FormatButton { iconName: "subscript"; on: bar.s.subscript === true; enabled: bar.markup; tip: "Subscript"; onClicked: bar.editor.format("subscript") }
        Separator {}
        FormatButton {
            objectName: "bulletButton"
            iconName: "list"; on: bar.s.list === 1; enabled: bar.markup; tip: "Bullet list (Ctrl+Shift+8)"; onClicked: bar.list("bullet")
            ListHint { id: listHint }
        }
        FormatButton { iconName: "listNumbers"; on: bar.s.list === 2; enabled: bar.markup; tip: "Numbered list (Ctrl+Shift+7)"; onClicked: bar.list("numbered") }
        FormatButton { iconName: "blockquote"; on: bar.s.quote === true; enabled: bar.markup; tip: "Quote"; onClicked: bar.editor.format("quote") }
        Separator {}
        FormatButton { iconName: "math"; on: bar.s.math === true; enabled: bar.markup || bar.s.math === true; tip: "Math (Ctrl+M)"; onClicked: bar.editor.format("math") }
        FormatButton { iconName: "mathFunction"; on: bar.s.displayMath === true; enabled: bar.markup || bar.s.displayMath === true; tip: "Display math (Ctrl+Shift+M)"; onClicked: bar.editor.format("displayMath") }
        Separator {}
        // A link: the address and text asked in a popover (in a link, the link taken off).
        FormatButton {
            objectName: "linkButton"
            iconName: "link"; on: bar.s.link === true; enabled: bar.markup; tip: "Link (Ctrl+Shift+K)"
            onClicked: bar.s.link === true ? bar.editor.format("link") : linkPopover.openFor()
            LinkPopover { id: linkPopover; editor: bar.editor }
        }
        FormatButton { iconName: "notes"; on: bar.s.footnote === true; enabled: bar.markup; tip: "Footnote (Ctrl+Alt+F)" + (hovered && bar.animated() ? ". On this slide with steps it is numbered again on each step" : ""); onClicked: bar.editor.format("footnote") }
        FormatButton { iconName: "at"; enabled: bar.markup; tip: "Reference to a label (@)"; onClicked: bar.editor.insertReference() }
        FormatButton { iconName: "photo"; enabled: bar.markup; tip: "Figure with an image…"; onClicked: bar.figureRequested() }
        FormatButton {
            objectName: "tableButton"
            iconName: "table"; enabled: bar.markup; tip: "Table"; onClicked: tableGrid.openFor()
            TableGrid { id: tableGrid; editor: bar.editor }
        }
        Separator {}
        T.AbstractButton {
            id: insertButton
            objectName: "insertButton"
            width: insertLabel.implicitWidth + 36
            height: 28
            enabled: bar.markup
            focusPolicy: Qt.TabFocus
            hoverEnabled: true
            opacity: enabled ? 1 : 0.32
            onClicked: insertMenu.popup(insertButton, 0, height + 4)
            background: Rectangle {
                radius: 6
                border.width: insertButton.visualFocus ? 2 : 0
                border.color: Theme.accent
                color: insertMenu.visible || insertButton.down ? Theme.neutral : insertButton.hovered ? Theme.hover : "transparent"
            }
            contentItem: Item {
                UiText { id: insertLabel; x: 10; anchors.verticalCenter: parent.verticalCenter; text: "Insert" }
                Icon { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; name: "chevronDown"; size: 14; color: Theme.muted }
            }
        }
        Separator {}
        // The AI assistant's requests, written and sent from the dock under the pages.
        FormatButton { objectName: "aiQuestionButton"; iconName: "sparkles"; enabled: bar.markup; tip: "Ask the AI a question here (a note in the text)"; onClicked: bar.inserts.run("insert-ai") }
        FormatButton { objectName: "aiConversationButton"; iconName: "users"; enabled: bar.markup; tip: "An AI conversation, typeset on the page"; onClicked: bar.inserts.run("insert-ai-conversation") }
    }

    BibEntryDialog { id: bibDialog; editor: bar.editor }
    InsertMenu {
        id: insertMenu
        onAction: name => bar.inserts.run(name)
        onClosed: if (!bar.inserts.bibDialog.visible) bar.editor.forceEditorFocus()
    }

    PMenu {
        id: styleMenu
        PMenuItem { text: "Body text"; radio: true; checked: bar.paragraphStyle === "Body text"; shortcutText: "Ctrl+Alt+0"; onTriggered: bar.editor.format("paragraph") }
        PMenuItem { text: "Heading 1"; radio: true; checked: bar.s.heading === 1; shortcutText: "Ctrl+Alt+1"; font.pixelSize: Theme.body + 4; font.weight: Font.DemiBold; onTriggered: bar.editor.format("heading1") }
        PMenuItem { text: "Heading 2"; radio: true; checked: bar.s.heading === 2; shortcutText: "Ctrl+Alt+2"; font.pixelSize: Theme.body + 2; font.weight: Font.DemiBold; onTriggered: bar.editor.format("heading2") }
        PMenuItem { text: "Heading 3"; radio: true; checked: bar.s.heading === 3; shortcutText: "Ctrl+Alt+3"; font.weight: Font.DemiBold; onTriggered: bar.editor.format("heading3") }
        PMenuSeparator {}
        PMenuItem { text: "Bullet list"; radio: true; checked: bar.s.list === 1; shortcutText: "Ctrl+Shift+8"; onTriggered: bar.list("bullet") }
        PMenuItem { text: "Numbered list"; radio: true; checked: bar.s.list === 2; shortcutText: "Ctrl+Shift+7"; onTriggered: bar.list("numbered") }
        PMenuItem { text: "Quote"; radio: true; checked: bar.s.quote === true; onTriggered: bar.editor.format("quote") }
        onClosed: bar.editor.forceEditorFocus()
    }

    Hairline { anchors.bottom: parent.bottom; width: parent.width }
}
