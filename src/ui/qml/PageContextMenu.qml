import QtQuick
import PeerType
import "SlideText.js" as SlideText

// The right button's menu on the pages: a misspelt word's corrections and the edit menu's
// commands (EditContextMenu), then what the pages know of the place clicked: Show in source,
// the paragraph or list item (on a heading, its section) moved up or down (Alt+Up and
// Alt+Down), and in a slide, Duplicate slide and Delete slide (SlideCommands).
EditContextMenu {
    id: menu
    signal sourceWanted()
    readonly property SlideCommands slides: SlideCommands { editor: menu.editor }
    // Worked out as the menu opens: whether the item can move each way, and whether the cursor
    // is in a slide.
    property bool canMoveUp: false
    property bool canMoveDown: false
    property bool inSlide: false

    function movable(direction) {
        const e = menu.editor
        return e.path.endsWith(".typ")
               && e.sourceText.lineMove(e.textRange(0, e.length), e.selectionStart, e.selectionEnd, direction, true) !== null
    }
    onAboutToShow: {
        canMoveUp = movable(-1)
        canMoveDown = movable(1)
        inSlide = SlideText.slideAt(slides.slides(), editor.cursorPosition) >= 0
    }

    PMenuSeparator {}
    PMenuItem { objectName: "pageShowInSource"; text: "Show in source"; iconName: "code"; shortcutText: "Ctrl+Enter"; onTriggered: menu.sourceWanted() }
    PMenuItem { objectName: "pageMoveUp"; text: "Move item up"; iconName: "chevronUp"; shortcutText: "Alt+Up"; enabled: menu.canMoveUp
                onTriggered: menu.editor.sourceText.moveLines(-1, true) }
    PMenuItem { objectName: "pageMoveDown"; text: "Move item down"; iconName: "chevronDown"; shortcutText: "Alt+Down"; enabled: menu.canMoveDown
                onTriggered: menu.editor.sourceText.moveLines(1, true) }
    PMenuSeparator { visible: menu.inSlide; height: visible ? implicitHeight : 0 }
    PMenuItem { objectName: "pageDuplicateSlide"; text: "Duplicate slide"; iconName: "copy"; visible: menu.inSlide; height: visible ? implicitHeight : 0
                onTriggered: menu.slides.runAt("slide-duplicate", menu.editor.cursorPosition, menu.editor.cursorPosition) }
    PMenuItem { objectName: "pageDeleteSlide"; text: "Delete slide"; iconName: "trash"; visible: menu.inSlide; height: visible ? implicitHeight : 0
                onTriggered: menu.slides.runAt("slide-delete", menu.editor.cursorPosition, menu.editor.cursorPosition) }
}
