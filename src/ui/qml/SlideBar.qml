pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Typstuff
import "SlideText.js" as SlideText
import "RevealEdits.js" as RevealEdits
import "SlideCount.js" as SlideCount

// In the dock, while the cursor is in a slide: the commands on the whole slide (select,
// duplicate, delete, move up or down: SlideCommands), a button to its speaker note when it has
// one, in a typslides slide whose `subslides:` hides steps or makes pages too many the offer to
// set it right (SlideCount.js), and the step the bullet or paragraph at the cursor is revealed from, which writes, changes or (cleared)
// takes away the `#uncover("N-")[...]` around it, or moves the #pause lines above it
// (RevealEdits.js).
RowLayout {
    id: bar
    required property var host // PageCards: editor, info (changes as the cursor moves), applyEdit, done
    readonly property var editor: host.editor
    readonly property SlideCommands commands: SlideCommands { editor: bar.editor }
    // The slide at the cursor and what is there to reveal: {slide, step, possible, by, notes,
    // offer}, or null.
    readonly property var here: {
        void host.info // read again as the cursor moves or the text changes
        const t = editor.textRange(0, editor.length)
        const list = SlideText.slides(t, host.editor.language.id)
        const i = SlideText.slideAt(list, editor.cursorPosition)
        if (i < 0)
            return null
        // Reveal from step writes Typst's #pause and #uncover: beamer's overlays are typed in the source.
        const reveal = latex ? { step: "", possible: false, by: "" } : RevealEdits.stepAt(t, list[i], editor.cursorPosition)
        return { slide: list[i], step: reveal.step, possible: reveal.possible, by: reveal.by,
                 notes: notePattern.test(t.slice(list[i].start, list[i].end)), offer: SlideCount.offer(t, list[i]) }
    }
    visible: here !== null
    spacing: 2
    onHereChanged: if (!field.activeFocus) { field.text = here ? here.step : ""; problem = "" }
    // Why what was typed in the field was not taken (not a number, past the slide's steps), shown
    // beside it until it is typed again; "" when nothing is wrong.
    property string problem: ""

    function reveal(typed) {
        const t = editor.textRange(0, editor.length)
        const checked = here ? RevealEdits.checkStep(t, here.slide, typed) : { step: NaN }
        problem = checked.error ?? ""
        if (problem !== "")
            return // the keyboard stays in the field, to type another
        const edit = here ? RevealEdits.reveal(t, here.slide, editor.cursorPosition, checked.step) : null
        if (edit) {
            host.applyEdit(edit)
            editor.setCursor(edit.cursor)
        }
        host.done()
    }
    // A slide's speaker note: Typst's `// NOTE:` line, beamer's \note{…}.
    readonly property bool latex: editor.language.id === "latex"
    readonly property var notePattern: latex ? /\\note\s*(\[[^\]\n]*\])?\{/ : /\/\/ NOTE:[ \t]*/
    // The slide's speaker note in the source, the cursor at its words.
    function goToNote() {
        const t = editor.textRange(here.slide.start, here.slide.end)
        const found = notePattern.exec(t)
        if (!found)
            return
        editor.sideRequested("source")
        editor.setCursor(here.slide.start + found.index + found[0].length)
        editor.forceEditorFocus()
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
    // Selecting has a word, not an icon: no icon says it apart from a new slide's or a file's.
    SlideButton { objectName: "slideSelect"; text: "Select"; font.pixelSize: Theme.small; implicitWidth: implicitContentWidth + 12; command: "slide-select"; tip: "Select the whole slide in the source (its call or heading to its end)" }
    SlideButton { objectName: "slideDuplicate"; iconName: "copy"; command: "slide-duplicate"; tip: "Duplicate the slide: a copy goes after it" }
    SlideButton { objectName: "slideDelete"; iconName: "trash"; command: "slide-delete"; tip: "Delete the slide" }
    SlideButton { objectName: "slideUp"; iconName: "chevronUp"; command: "slide-up"; tip: "Move the slide up (before the one above) · Ctrl+Alt+Up" }
    SlideButton { objectName: "slideDown"; iconName: "chevronDown"; command: "slide-down"; tip: "Move the slide down (after the one below) · Ctrl+Alt+Down" }
    PButton {
        objectName: "slideNotesMark"
        visible: bar.here !== null && bar.here.notes
        variant: "ghost"
        iconName: "notes"
        implicitWidth: 26
        implicitHeight: 24
        Layout.leftMargin: 4
        Accessible.name: "Go to the speaker note"
        ToolTip.visible: hovered
        ToolTip.delay: 500
        ToolTip.text: "Speaker note: go to it in the source"
        onClicked: bar.goToNote()
    }
    PButton {
        objectName: "slideStepsOffer"
        visible: bar.here !== null && bar.here.offer !== null
        variant: "ghost"
        text: visible ? SlideCount.label(bar.here.offer) : ""
        font.pixelSize: Theme.small
        implicitHeight: 24
        Layout.leftMargin: 4
        ToolTip.visible: hovered
        ToolTip.delay: 500
        ToolTip.text: "typslides counts the #pause lines and the #uncover and #only at the slide's top level, not those inside another: "
                      + (visible && bar.here.offer.remove ? "they make its steps, so subslides: is not needed"
                         : "writes subslides: in the slide's call, so that every step shows and no page more")
        onClicked: bar.commands.fitSteps(bar.here.slide.start)
    }
    Item { Layout.fillWidth: true }
    UiText {
        objectName: "revealProblem"
        visible: bar.problem !== ""
        Layout.maximumWidth: Math.max(80, bar.width * 0.4)
        text: bar.problem
        color: Theme.dangerText
        font.pixelSize: Theme.small
        elide: Text.ElideRight
        ToolTip.visible: problemHover.hovered && truncated
        ToolTip.text: bar.problem
        HoverHandler { id: problemHover }
    }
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
        placeholderText: "—"
        text: bar.here ? bar.here.step : "" // kept up by onHereChanged once typed in
        Accessible.name: "Reveal from step"
        ToolTip.visible: hovered && !activeFocus
        ToolTip.delay: 500
        ToolTip.text: bar.here && bar.here.by === "pause"
                      ? "The step the bullet or paragraph shows from, by the #pause lines before it: another step adds or takes away #pause lines above it (what follows moves too); at most one past the slide's last step"
                      : "The step the bullet or paragraph at the cursor shows from (#uncover); empty: always; at most one past the slide's last step"
        Keys.onReturnPressed: bar.reveal(text)
        Keys.onEnterPressed: bar.reveal(text)
        Keys.onEscapePressed: { text = bar.here ? bar.here.step : ""; bar.problem = ""; bar.host.done() }
        onTextEdited: bar.problem = ""
    }
}
