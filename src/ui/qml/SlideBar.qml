pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import PeerType
import "SlideText.js" as SlideText
import "RevealEdits.js" as RevealEdits

// In the dock, while the cursor is in a slide: the commands on the whole slide (select,
// duplicate, delete, move up or down: SlideCommands), a mark when it has speaker notes, and the
// step the bullet or paragraph at the cursor is revealed from, which writes, changes or (cleared)
// takes away the `#uncover("N-")[...]` around it, or moves the #pause lines above it
// (RevealEdits.js).
RowLayout {
    id: bar
    required property var host // PageCards: editor, info (changes as the cursor moves), applyEdit, done
    readonly property var editor: host.editor
    readonly property SlideCommands commands: SlideCommands { editor: bar.editor }
    // The slide at the cursor and what is there to reveal: {slide, step, possible, by, notes}, or
    // null.
    readonly property var here: {
        void host.info // read again as the cursor moves or the text changes
        const t = editor.textRange(0, editor.length)
        const list = SlideText.slides(t)
        const i = SlideText.slideAt(list, editor.cursorPosition)
        if (i < 0)
            return null
        const reveal = RevealEdits.stepAt(t, list[i], editor.cursorPosition)
        return { slide: list[i], step: reveal.step, possible: reveal.possible, by: reveal.by,
                 notes: /\/\/ NOTE:/.test(t.slice(list[i].start, list[i].end)) }
    }
    visible: here !== null
    spacing: 2
    onHereChanged: if (!field.activeFocus) field.text = here ? here.step : ""

    function reveal(step) {
        const edit = here ? RevealEdits.reveal(editor.textRange(0, editor.length), here.slide, editor.cursorPosition, step) : null
        if (edit) {
            host.applyEdit(edit)
            editor.setCursor(edit.cursor)
        }
        host.done()
    }

    component SlideButton: PButton {
        property string command
        property string tip
        variant: "ghost"
        implicitWidth: 26
        implicitHeight: 24
        Accessible.name: tip
        ToolTip.visible: hovered
        ToolTip.delay: 500
        ToolTip.text: tip
        onClicked: bar.commands.run(command)
    }
    UiText { text: "Slide"; color: Theme.muted; font.pixelSize: Theme.small; rightPadding: 4 }
    SlideButton { objectName: "slideSelect"; iconName: "file"; command: "slide-select"; tip: "Select the slide" }
    SlideButton { objectName: "slideDuplicate"; iconName: "copy"; command: "slide-duplicate"; tip: "Duplicate the slide" }
    SlideButton { objectName: "slideDelete"; iconName: "trash"; command: "slide-delete"; tip: "Delete the slide" }
    SlideButton { objectName: "slideUp"; iconName: "chevronUp"; command: "slide-up"; tip: "Move the slide up" }
    SlideButton { objectName: "slideDown"; iconName: "chevronDown"; command: "slide-down"; tip: "Move the slide down" }
    Icon {
        objectName: "slideNotesMark"
        visible: bar.here !== null && bar.here.notes
        name: "notes"
        size: 14
        color: Theme.muted
        Layout.leftMargin: 6
        HoverHandler { id: notesHover }
        ToolTip.visible: notesHover.hovered
        ToolTip.delay: 500
        ToolTip.text: "Has speaker notes (// NOTE: lines)"
    }
    Item { Layout.fillWidth: true }
    UiText {
        text: "Reveal from step"
        color: bar.here && bar.here.possible ? Theme.muted : Theme.faint
        font.pixelSize: Theme.small
    }
    PTextField {
        id: field
        objectName: "revealField"
        implicitWidth: 44
        implicitHeight: 26
        enabled: bar.here !== null && bar.here.possible
        horizontalAlignment: Text.AlignHCenter
        validator: IntValidator { bottom: 1; top: 99 }
        placeholderText: "—"
        text: bar.here ? bar.here.step : "" // kept up by onHereChanged once typed in
        Accessible.name: "Reveal from step"
        ToolTip.visible: hovered && !activeFocus
        ToolTip.delay: 500
        ToolTip.text: bar.here && bar.here.by === "pause"
                      ? "The step the bullet or paragraph shows from, by the #pause lines before it: another step adds or takes away #pause lines above it (what follows moves too)"
                      : "The step the bullet or paragraph at the cursor shows from (#uncover); empty: always"
        Keys.onReturnPressed: bar.reveal(text)
        Keys.onEnterPressed: bar.reveal(text)
        Keys.onEscapePressed: { text = bar.here ? bar.here.step : ""; bar.host.done() }
    }
}
