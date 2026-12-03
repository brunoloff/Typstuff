import QtQuick
import QtTest
import Typstuff

// CP-14, CP-15: compile errors where they are. In the source: a mark behind the line number, a
// wavy line under the error, a card while the cursor is on it or the mouse over its line. On the
// pages (from before the error): what was typed since drawn where it goes, and the card.
AppCase {
    name: "Errors"

    readonly property string doc: "= Notes\n\nFirst paragraph here.\n\nSecond paragraph here.\n"

    function initTestCase() { openProject({ "main.typ": doc }, "main.typ") }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        setText(doc, 0)
        tryCompare(Workspace, "errorCount", 0, 5000)
    }
    function sourceCard() { return findChild(editor, "errorCard") }

    function test_the_source_marks_an_error_and_its_card_says_what_it_is() {
        toSource()
        place(after("First paragraph"))
        type(" <oops")
        tryVerify(() => Workspace.errorCount > 0, 5000, "an unclosed label fails the compile")
        tryVerify(() => sourceCard().visible, 3000, "the cursor is on it: the card")
        verify(editor.errorMarks.errorLines.indexOf(3) >= 0, "a mark on line 3: " + JSON.stringify(editor.errorMarks.errorLines))
        verify(findChild(editor, "wave") !== null, "a wavy line under it")
        verify(editor.errorMarks.shown[0].message.indexOf("unclosed label") >= 0, editor.errorMarks.shown[0].message)
        place(at("Second"))
        tryVerify(() => !sourceCard().visible, 2000, "elsewhere: no card")
        const r = editor.textArea.positionToRectangle(at("First"))
        mouseMove(editor.textArea, r.x + 2, r.y + r.height / 2)
        tryVerify(() => sourceCard().visible, 2000, "the mouse over its line: the card")
        mouseMove(editor.textArea, 2, editor.textArea.height - 4)
        tryVerify(() => !sourceCard().visible, 2000)
    }
    function test_on_the_pages_an_error_shows_as_code_and_the_rest_as_it_is() {
        toPage()
        place(after("First paragraph"))
        type(" <oops more")
        tryVerify(() => Workspace.errorCount > 0, 5000)
        tryVerify(() => Workspace.errorsShownAsCode, 5000, "the pages show the text now, its error as code")
        verify(!(Workspace.carets.typedAhead.text), "nothing the pages lack: " + JSON.stringify(Workspace.carets.typedAhead))
        // My caret is after what was typed, on the page, exactly.
        caretSettled()
        const c = myCaret()
        verify(c && c.exact, "my caret: " + JSON.stringify(c))
        const word = Workspace.carets.caretAt(editor.path, after(" <oops more") - 1)
        verify(Math.abs(c.top - word.top) < 1 && c.x > word.x, "after the typed text, on its line")
        // A click on the code is a place in the real text.
        const inCode = Workspace.carets.caretAt(editor.path, at("<oops") + 2)
        const found = Workspace.carets.positionAt(inCode.page, inCode.x + 0.5, inCode.top + inCode.height / 2)
        verify(Math.abs(found.position - (at("<oops") + 2)) <= 1, "in the code: " + JSON.stringify(found) + " vs " + (at("<oops") + 2))
        // The error in the dock while the cursor is in it, with the fix for a plain <.
        place(at("<oops") + 2)
        tryCompare(preview.pageDock, "showing", "error", 3000)
        // The mouse over it: its card on the page (the cursor's goes to the dock).
        const errors = findChild(preview, "typedAhead").parent
        verify(!errors.cardPopup.visible, "no card for the cursor on the page")
        const wave = findChild(preview, "pageWave")
        mouseMove(wave, wave.width / 2, 2)
        tryVerify(() => errors.cardPopup.visible, 3000, "the mouse's card")
        mouseMove(preview, 5, 5)
        tryVerify(() => !errors.cardPopup.visible, 3000)
        // A card the mouse brought (as over what was typed, which hides without saying the mouse
        // left) goes with the error when it is fixed.
        errors.hovered = { list: [Workspace.diagnostics[0]], x: 10, y: 10 }
        tryVerify(() => errors.cardPopup.visible, 3000)
        const fixed = text().replace(" <oops", " \\<oops")
        editor.replaceRange(0, text().length, fixed)
        tryCompare(Workspace, "errorCount", 0, 5000)
        tryVerify(() => !errors.cardPopup.visible, 3000, "no card left for a fixed error")
        editor.replaceRange(0, text().length, fixed.replace(" \\<oops", " <oops"))
        tryVerify(() => Workspace.errorCount > 0, 5000)
        place(at("<oops") + 2)
        tryCompare(preview.pageDock, "showing", "error", 3000)
        const fix = findChild(preview.pageDock, "dockPlainFix")
        verify(fix && fix.visible, "Make it a plain <")
        tryVerify(() => preview.pageDock.height === preview.pageDock.wantedHeight, 3000, "the dock has grown")
        mouseClick(fix)
        tryVerify(() => text().indexOf("\\<oops") >= 0, 3000, JSON.stringify(text()))
        tryCompare(Workspace, "errorCount", 0, 5000)
        tryVerify(() => !Workspace.errorsShownAsCode && preview.pageDock.showing !== "error", 3000, "fixed: the pages as they are")
    }
    // An error shown as code elsewhere leaves the pages up to date: what is typed away from it
    // is never drawn as not compiled (no red chip before each letter shows).
    function test_typing_beside_an_error_shown_as_code_draws_no_chip() {
        toPage()
        place(after("First paragraph"))
        type(" <oops")
        tryVerify(() => Workspace.errorsShownAsCode, 5000, "the error shows as code")
        const chip = findChild(preview, "typedAhead")
        let seenAhead = false
        let seenChip = false
        const watch = () => {
            seenAhead = seenAhead || Workspace.carets.typedAhead.text !== undefined
            seenChip = seenChip || chip.visible
        }
        Workspace.carets.caretsChanged.connect(watch)
        try {
            place(after("Second paragraph"))
            for (const letter of "abcdef") {
                typeRaw(letter)
                watch()
                wait(30)
            }
            tryVerify(() => text().indexOf("paragraphabcdef") >= 0, 3000)
            settle(500)
        } finally {
            Workspace.carets.caretsChanged.disconnect(watch)
        }
        verify(seenAhead, "the pages were behind the typing for a moment")
        verify(!seenChip, "but no chip: the next compile shows it")
    }
    // An equation being typed shows as it last compiled while it has an error (a name half
    // typed): the pages keep it, not as code; my caret stays on its line, after it.
    function test_an_equation_being_typed_keeps_its_last_rendering() {
        setText("= Notes\n\nThe set ${ i : x_i }$ here.\n", 0)
        tryCompare(Workspace, "errorCount", 0, 5000)
        toPage()
        place(after("x_i }"))
        typeRaw("s") // a letter alone is a name: it compiles, and is the equation as it last was
        tryVerify(() => Workspace.carets.caretAt(editor.path, at("here")).x > 0 && Workspace.errorCount === 0, 5000)
        settle(300)
        const before = Workspace.carets.caretAt(editor.path, at("here"))
        typeRaw("u")
        tryVerify(() => Workspace.errorCount > 0 && Workspace.errorsShownAsCode, 5000, "unknown variable, shown")
        caretSettled()
        const c = myCaret()
        const shown = Workspace.carets.caretAt(editor.path, at("here"))
        verify(c && Math.abs(c.top - shown.top) < 1, "my caret on the equation's line: " + JSON.stringify(c))
        verify(Math.abs(shown.x - before.x) < 0.5, "the text after it has not moved: the equation as it was: " + before.x + " -> " + shown.x)
        typeRaw("bset.eq")
        tryCompare(Workspace, "errorCount", 0, 5000)
        verify(!Workspace.errorsShownAsCode, "finished: as it is")
    }
    function test_the_status_says_the_pages_are_from_before_the_error() {
        toSource()
        place(after("First paragraph"))
        type(" <oops")
        tryVerify(() => Workspace.errorCount > 0, 5000)
        tryVerify(() => findChild(win, "compileTime").text.indexOf("as code") >= 0, 3000, findChild(win, "compileTime").text)
        // On the pages, in a narrow window, the long status texts are cut short, never drawn
        // over each other.
        toPage()
        const width = win.width
        win.width = 760
        try {
            settle(200)
            const time = findChild(win, "compileTime")
            const typing = findChild(editor, "typingOnPages")
            const place = findChild(editor, "cursorPlace")
            verify(typing.visible)
            const right = item => item.mapToItem(win.contentItem, item.paintedWidth, 0).x
            const left = item => item.mapToItem(win.contentItem, 0, 0).x
            for (const item of [time, typing])
                verify(item.paintedWidth <= item.width + 1, item.objectName + " cut short to fit: " + item.paintedWidth + " in " + item.width)
            verify(right(time) <= left(typing) + 1, "the compile time before the hint: " + right(time) + " vs " + left(typing))
            verify(right(typing) <= left(place) + 1, "the hint before Ln/Col: " + right(typing) + " vs " + left(place))
            verify(place.paintedWidth <= place.width + 1, "Ln/Col whole")
        } finally {
            win.width = width
        }
    }
    // One thing at a time: while completions are open nothing else shows; the card of an error
    // being typed waits for a pause.
    function test_completions_first_and_no_nagging_while_typing() {
        toSource()
        place(after("First paragraph"))
        type(" #out")
        tryVerify(() => editor.completionPopup.visible, 5000, "completions for #out")
        tryVerify(() => Workspace.errorCount > 0, 5000, "a name half typed is an error")
        compare(editor.errorMarks.shown.length, 0, "no error card over the completions")
        verify(!editor.paramCard.opened, "no parameter card either")
        keyClick(Qt.Key_Escape)
        tryVerify(() => !editor.completionPopup.visible, 2000)
        tryVerify(() => sourceCard().visible, 4000, "after a pause, the error's card")
        editor.replaceRange(at(" #out"), after(" #out"), "")
        tryCompare(Workspace, "errorCount", 0, 5000)
    }
    // A bracket left open (a call being typed, closers not typed for you) counts as one error, not
    // one for everything after it.
    function test_an_unclosed_bracket_is_one_error() {
        toSource()
        Workspace.settings.closeBrackets = false
        place(after("First paragraph here."))
        typeRaw(" #figure(")
        Workspace.settings.closeBrackets = true
        tryVerify(() => Workspace.errorCount > 0, 5000)
        settle(300)
        compare(Workspace.errorCount, 1, JSON.stringify(Workspace.diagnostics.map(d => d.message)))
        verify(Workspace.diagnostics[0].message.indexOf("unclosed") >= 0)
        editor.replaceRange(at(" #figure("), after(" #figure("), "")
        tryCompare(Workspace, "errorCount", 0, 5000)
    }
    // CP-17: a "Not up to date" badge over the pages while they are the last good compile's:
    // not while the errors show as code (the pages are the text now), nor without errors.
    // CP-14: on the last lines of the view the card goes over the line, inside the editor; at
    // the top, under it.
    function test_the_card_stays_inside_the_view() {
        toSource()
        setText(doc + "\nFiller.\n".repeat(80) + "\nLast words", 0)
        place(after("Last words"))
        type(" <oops")
        tryVerify(() => sourceCard().visible, 5000, "the cursor is on it: the card")
        editor.ensureCursorVisible()
        const card = sourceCard()
        const flick = editor.flick
        tryVerify(() => card.y < card.line.y, 2000, "over the line: " + card.y + " vs " + card.line.y)
        const bottom = card.parent.mapToItem(flick, 0, card.y + card.height).y
        verify(bottom <= flick.height, "inside the view: " + bottom + " of " + flick.height)
        setText(doc, 0)
        place(after("First paragraph"))
        type(" <oops")
        tryVerify(() => card.visible, 5000)
        tryVerify(() => card.y > card.line.y, 2000, "room under the line: under it")
    }
    function test_a_badge_while_the_pages_are_behind() {
        const badge = findChild(preview, "staleBadge")
        verify(!badge.visible, "no error: no badge")
        toSource()
        place(after("First paragraph"))
        type(" <oops")
        tryVerify(() => Workspace.errorsShownAsCode, 5000)
        verify(!badge.visible, "errors shown as code: no badge")
        setText(doc, 0)
        tryCompare(Workspace, "errorCount", 0, 5000)
        verify(!badge.visible, "fixed: no badge")
        // The pages behind (an error even marked code cannot compile; the status says "Pages
        // from the last compile without errors"): the badge. Not over a past commit.
        const behind = createTemporaryObject(badgeMaker, preview, { errors: 1, shownAsCode: false, pastCommit: false })
        verify(behind.visible, "the pages behind: the badge")
        behind.pastCommit = true
        verify(!behind.visible, "a past commit shown: its banner, no badge")
    }
    Component { id: badgeMaker; StaleBadge {} }
}
