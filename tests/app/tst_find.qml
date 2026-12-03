import QtQuick
import QtTest
import Typstuff

// NV-10…NV-14: find in the file and replace (Ctrl+F, Ctrl+H, F3), the project search on
// Ctrl+Shift+F with its options, counts and replace.
AppCase {
    name: "Find"

    readonly property string mainText: "= Intro\n\nAlpha tensor words.\n\nA Tensor, tensors.\n\n"
        + "#include \"part.typ\"\n\nThe tensor end.\n"
    readonly property string partText: "= Part\n\nA tensor in the part.\n"
    readonly property var bar: editor ? editor.findBar : null
    readonly property var finder: bar ? bar.finder : null
    readonly property var search: win ? win.sidePanelItem.searchPanelItem : null

    function initTestCase() { openProject({ "main.typ": mainText, "part.typ": partText }) }
    function init() {
        if (bar.opened)
            bar.close()
        bar.findField.text = ""
        bar.replaceField.text = ""
        if (editor.path !== "main.typ")
            openFile("main.typ")
        setText(mainText, 0)
        toSource()
        win.showPanel("files")
    }
    // The project search's rows shown, each a SearchHitRow.
    function rowsIn(item) {
        let rows = item.objectName === "searchHitRow" ? [item] : []
        for (let i = 0; i < item.children.length; ++i)
            rows = rows.concat(rowsIn(item.children[i]))
        return rows
    }
    function findOpen(query) {
        press(Qt.Key_F, Qt.ControlModifier)
        tryVerify(() => bar.opened && bar.findField.activeFocus, 2000, "the find bar has the keyboard")
        if (query !== undefined) {
            bar.findField.text = query
            settle(50)
        }
    }

    // NV-10: Ctrl+F finds in the file, from the selection; Enter, Shift+Enter, F3, Shift+F3 step.
    function test_ctrl_f_finds_in_the_file() {
        editor.select(at("tensor words"), after("tensor"))
        findOpen()
        compare(bar.findField.text, "tensor", "the selection is the query")
        compare(win.panel, "files", "not the project search")
        compare(finder.matches.length, 4, "case aside, inside tensors too")
        compare(finder.current, 0, "the selection is the first")
        const starts = finder.matches.map(m => m.start)
        const before = text()
        keyClick(Qt.Key_Return)
        compare(editor.selectionStart, starts[1], "Enter: the next")
        compare(editor.selectedText, "Tensor")
        keyClick(Qt.Key_Return, Qt.ShiftModifier)
        compare(editor.selectionStart, starts[0], "Shift+Enter: back")
        keyClick(Qt.Key_F3)
        compare(editor.selectionStart, starts[1], "F3: the next")
        keyClick(Qt.Key_F3, Qt.ShiftModifier)
        keyClick(Qt.Key_F3, Qt.ShiftModifier)
        compare(editor.selectionStart, starts[3], "Shift+F3 round the start: the last")
        verify(bar.findField.activeFocus, "the field keeps the keyboard")
        compare(text(), before, "the keys never reached the text")
        keyClick(Qt.Key_Escape)
        verify(!bar.opened, "Esc closes it")
        verify(editor.editorFocused, "back to the text")
        compare(editor.selectionStart, starts[3], "the match it was on stays selected")
    }
    // NV-10: typing finds the first match after the cursor; none says so.
    function test_typing_finds_from_the_cursor() {
        editor.setCursor(at("The tensor end"))
        findOpen("tensor")
        compare(editor.selectionStart, at("tensor end"), "the first after the cursor")
        bar.findField.text = "nothing like it"
        compare(finder.matches.length, 0)
        compare(finder.current, -1)
        keyClick(Qt.Key_Return) // nothing to go to
        verify(bar.opened)
    }
    // NV-11: match case and whole word.
    function test_find_options() {
        findOpen("tensor")
        compare(finder.matches.length, 4)
        finder.matchCase = true
        compare(finder.matches.length, 3, "not Tensor")
        finder.wholeWord = true
        compare(finder.matches.length, 2, "not tensors")
        finder.matchCase = false
        compare(finder.matches.length, 3)
        finder.wholeWord = false
    }
    // NV-10: the matches marked in the source and on the pages, found again after an edit.
    function test_matches_marked_in_source_and_pages() {
        findOpen("tensor")
        const marks = findChild(area, "sourceFindMarks")
        verify(marks !== null)
        compare(marks.shown.length, 4, "all in view")
        tryVerify(() => finder.pageAreas.length >= 4, 3000, "on the pages: " + JSON.stringify(finder.pageAreas))
        verify(finder.pageAreas.some(a => a.current), "the current one stands out")
        editor.replaceRange(at("Alpha"), at("Alpha"), "tensor ")
        tryVerify(() => finder.matches.length === 5, 2000, "found again after an edit")
        bar.close()
        compare(finder.pageAreas.length, 0, "closed: no marks")
        compare(finder.matches.length, 0)
    }
    // NV-12: Ctrl+H replaces one at a time (Enter in the replace field) or all, each undoable.
    function test_replace_in_the_file() {
        editor.select(at("tensor words"), after("tensor"))
        press(Qt.Key_H, Qt.ControlModifier)
        tryVerify(() => bar.opened && bar.replaceShown && bar.replaceField.activeFocus, 2000, "Ctrl+H: the replace field")
        bar.replaceField.text = "matrix"
        keyClick(Qt.Key_Return)
        verify(text().indexOf("Alpha matrix words") >= 0, "the first replaced")
        compare(finder.matches.length, 3)
        compare(editor.selectedText, "Tensor", "on to the next")
        bar.replaceAll()
        compare(text().toLowerCase().indexOf("tensor"), -1, "all replaced: " + text())
        verify(text().indexOf("A Matrix, matrixs.") >= 0, "the match's case kept")
        compare(Workspace.search("matrix", "main.typ").length, 3, "the edits went to the project")
        win.menuAction("undo")
        compare(text().toLowerCase().split("tensor").length - 1, 3, "one undo for Replace all")
        win.menuAction("undo")
        compare(text(), mainText, "and one for the first")
    }
    // NV-12: nothing to replace: the buttons do nothing, the text stays.
    function test_replace_with_no_match() {
        press(Qt.Key_H, Qt.ControlModifier)
        tryVerify(() => bar.opened && bar.findField.activeFocus, 2000, "no query: the find field first")
        bar.findField.text = "nothing like it"
        bar.replaceField.text = "x"
        bar.replaceOne()
        bar.replaceAll()
        compare(text(), mainText)
        // A match the text no longer has is left alone.
        compare(editor.source.replaceMatches([{ path: "main.typ", position: 0 }], "tensor", "x", {}), 0)
        compare(text(), mainText)
    }
    // NV-13: Ctrl+Shift+F searches the project, with match case, whole word and a count per file.
    function test_project_search_options_and_counts() {
        editor.select(at("tensor words"), after("tensor"))
        press(Qt.Key_F, Qt.ControlModifier | Qt.ShiftModifier)
        compare(win.panel, "search")
        verify(!bar.opened)
        tryVerify(() => search.hits.length === 4, 2000, "one per line: " + search.hits.length)
        compare(JSON.stringify(search.counts), JSON.stringify({ "main.typ": 4, "part.typ": 1 }))
        compare(Workspace.search("tensor", "main.typ", { matchCase: true, wholeWord: true }).length, 3)
        compare(Workspace.searchCounts("Tensor", { matchCase: true })["main.typ"], 1)
        compare(Object.keys(Workspace.searchCounts("  ")).length, 0)
    }
    // NV-14: F3 from the text steps through the project search's matches.
    function test_f3_steps_the_project_search() {
        press(Qt.Key_F, Qt.ControlModifier | Qt.ShiftModifier)
        search.find("tensor")
        tryVerify(() => search.hits.length === 4, 2000)
        editor.forceEditorFocus()
        keyClick(Qt.Key_F3)
        settle(100)
        compare(editor.selectionStart, search.hits[0].position, "F3: the first")
        keyClick(Qt.Key_F3)
        settle(100)
        compare(editor.selectionStart, search.hits[1].position, "F3: the next")
        keyClick(Qt.Key_F3, Qt.ShiftModifier)
        settle(100)
        compare(editor.selectionStart, search.hits[0].position, "Shift+F3: back")
        verify(!bar.opened, "not the find bar")
    }
    // NV-14: replace across the project, every match listed, an unticked one left; the other
    // file's replacement undone there.
    function test_project_replace() {
        press(Qt.Key_F, Qt.ControlModifier | Qt.ShiftModifier)
        search.replacing = true
        search.find("tensor")
        search.replaceField.text = "psi"
        tryVerify(() => search.hits.length === 5, 2000, "every match: " + search.hits.length)
        const kept = search.hits.find(h => h.path === "main.typ" && h.position === at("tensors"))
        search.toggle(kept)
        compare(search.ticked.length, 4)
        search.replaceTicked()
        verify(text().indexOf("Alpha psi words") >= 0 && text().indexOf("A Psi, tensors.") >= 0, text())
        tryVerify(() => search.hits.length === 1, 2000, "the one left out")
        openFile("part.typ")
        compare(text(), "= Part\n\nA psi in the part.\n")
        win.menuAction("undo")
        compare(text(), partText, "undone in the other file")
        search.replacing = false
        setText(partText, 0)
    }
    // NV-12: undoing Replace all puts the cursor on the first change, not at the top of the file.
    function test_undo_of_replace_all_goes_to_the_change() {
        const first = at("tensor words")
        editor.setCursor(at("The tensor end"))
        findOpen("tensor")
        bar.replaceField.text = "matrix"
        bar.replaceAll()
        win.menuAction("undo")
        compare(text(), mainText)
        cursorIs(first, "the first match replaced")
        // Only matches far down: the cursor goes there, still not to the top.
        bar.findField.text = "end"
        settle(50)
        bar.replaceAll()
        editor.setCursor(0)
        win.menuAction("undo")
        verify(cursor() >= at("end.") && cursor() <= after("end"), "at the one change: " + cursor())
    }
    // NV-14: a project replace undone in the file shown goes back to its first change, and the
    // toast says the other files' replacements are undone in those files.
    function test_project_replace_undo_and_other_files() {
        press(Qt.Key_F, Qt.ControlModifier | Qt.ShiftModifier)
        search.replacing = true
        search.find("tensor")
        search.replaceField.text = "psi"
        tryVerify(() => search.hits.length === 5, 2000, "every match: " + search.hits.length)
        search.toggle(search.hits.find(h => h.path === "main.typ" && h.position === at("tensor words")))
        const second = at("Tensor,")
        search.replaceTicked()
        const toast = findChild(editor, "toast")
        verify(toast.text.indexOf("part.typ") >= 0 && toast.text.indexOf("undo") >= 0, toast.text)
        editor.setCursor(0)
        win.menuAction("undo")
        compare(text(), mainText)
        cursorIs(second, "the first match replaced (the first one was left out)")
        openFile("part.typ")
        win.menuAction("undo")
        compare(text(), partText, "undone in the other file")
        // Replacing in this file alone: nothing about other files.
        openFile("main.typ")
        search.find("Alpha")
        search.replaceField.text = "Beta"
        search.searchNow()
        compare(search.hits.length, 1)
        search.replaceTicked()
        compare(toast.text, "Replaced 1 match")
        search.replacing = false
    }
    // NV-12: Ctrl+H, the query typed, Tab: the replace field (its old text selected, so typing
    // replaces it), then the buttons; Space on a button presses it once; Esc closes the bar
    // from any of its controls.
    function test_replace_bar_keyboard() {
        bar.replaceField.text = "old"
        press(Qt.Key_H, Qt.ControlModifier)
        tryVerify(() => bar.findField.activeFocus, 2000, "no query: the find field first")
        typeRaw("tensor")
        keyClick(Qt.Key_Tab)
        verify(bar.replaceField.activeFocus, "Tab: the replace field, not " + win.activeFocusItem)
        compare(bar.replaceField.selectedText, "old", "its old text selected")
        keyClick(Qt.Key_M)
        keyClick(Qt.Key_Space)
        keyClick(Qt.Key_X)
        compare(bar.replaceField.text, "m x", "typed over the old text, spaces too")
        compare(text(), mainText, "nothing replaced while typing")
        keyClick(Qt.Key_Tab)
        const replaceButton = findChild(bar, "replaceOneButton")
        verify(replaceButton.activeFocus, "then the Replace button")
        keyClick(Qt.Key_Space)
        verify(text().indexOf("Alpha m x words") >= 0, "Space pressed it once: " + text())
        compare(text().toLowerCase().split("tensor").length - 1, 3)
        keyClick(Qt.Key_Escape)
        verify(!bar.opened, "Esc from a button closes the bar")
        verify(area.activeFocus, "the keyboard back in the text")
        // Esc from the replace field too, and Shift+Tab from it goes back to the query.
        press(Qt.Key_H, Qt.ControlModifier)
        tryVerify(() => bar.replaceField.activeFocus, 2000)
        keyClick(Qt.Key_Backtab, Qt.ShiftModifier)
        verify(bar.findField.activeFocus, "Shift+Tab: the query")
        keyClick(Qt.Key_Tab)
        keyClick(Qt.Key_Escape)
        verify(!bar.opened)
        // An earlier query and no selection: Ctrl+H gives the keyboard to the query, selected.
        editor.setCursor(0)
        press(Qt.Key_H, Qt.ControlModifier)
        tryVerify(() => bar.findField.activeFocus, 2000, "the query, not " + win.activeFocusItem)
        verify(bar.findField.text !== "", "the earlier query kept")
        compare(bar.findField.selectedText, bar.findField.text, "selected, to type over")
        keyClick(Qt.Key_Escape)
    }
    // NV-12: Replace keeps the match's case unless Match case is on.
    function test_replace_keeps_the_case() {
        findOpen("tensor")
        bar.replaceShown = true
        bar.replaceField.text = "matrix"
        bar.replaceAll()
        verify(text().indexOf("Alpha matrix words.\n\nA Matrix, matrixs.") >= 0, text())
        verify(text().indexOf("The matrix end") >= 0)
        setText(mainText, 0)
        bar.findField.text = "Tensor"
        finder.matchCase = true // as test_find_options sets it (which ends the toggle's binding)
        bar.replaceAll()
        verify(text().indexOf("A matrix, tensors.") >= 0, "match case: as typed: " + text())
        finder.matchCase = false
    }
    // NV-12: a capitalised replacement goes in lowercase in place of a lowercase match
    // ("designer-prover" stays lowercase when Prover becomes Refuter), capitalised elsewhere.
    function test_replace_lowercases_for_a_lowercase_match() {
        findOpen("tensor")
        bar.replaceShown = true
        bar.replaceField.text = "Matrix"
        bar.replaceAll()
        verify(text().indexOf("Alpha matrix words.\n\nA Matrix, matrixs.") >= 0, text())
        verify(text().indexOf("The matrix end") >= 0, text())
    }
    // NV-14: the project replace keeps each match's case, and its list shows what each becomes.
    function test_project_replace_keeps_the_case() {
        press(Qt.Key_F, Qt.ControlModifier | Qt.ShiftModifier)
        search.replacing = true
        search.find("tensor")
        search.replaceField.text = "psi"
        tryVerify(() => search.hits.length === 5, 2000)
        const rows = rowsIn(search)
        const capital = rows.find(r => r.hit.position === at("Tensor,"))
        verify(capital !== undefined, rows.length + " rows")
        compare(capital.replacedBy, "Psi", "the list shows the replacement as it will go in")
        compare(rows.find(r => r.hit.position === at("tensor words")).replacedBy, "psi")
        search.replaceTicked()
        verify(text().indexOf("Alpha psi words.\n\nA Psi, psis.") >= 0, text())
        openFile("part.typ")
        win.menuAction("undo")
        openFile("main.typ")
        search.replacing = false
    }
    // NV-14: turning Replace on gives the keyboard to "Replace with"; off, back to the query.
    function test_replace_toggle_focuses_its_field() {
        press(Qt.Key_F, Qt.ControlModifier | Qt.ShiftModifier)
        search.find("tensor")
        const toggle = findChild(search, "replaceToggle")
        mouseClick(toggle)
        tryVerify(() => search.replaceField.activeFocus, 2000, "Replace on: its field")
        mouseClick(toggle)
        verify(!search.replacing)
        tryVerify(() => search.searchField.activeFocus, 2000, "Replace off: the query")
    }

    // NV-13: the headline counts what the files' counts count; a line of two is one row, "×2";
    // replacing lists each, the old text and the new apart.
    function test_project_counts_agree() {
        press(Qt.Key_F, Qt.ControlModifier | Qt.ShiftModifier)
        search.find("tensor")
        tryVerify(() => search.hits.length === 4, 2000)
        compare(findChild(search, "searchHeadline").text, "5 matches on 4 lines")
        const two = rowsIn(search).find(r => r.hit.position === at("Tensor,"))
        compare(two.hit.onLine, 2)
        const more = findChild(two, "searchHitMore")
        verify(more.visible && more.text === "×2", more.text)
        search.replacing = true
        search.replaceField.text = "psi"
        tryVerify(() => search.hits.length === 5, 2000)
        compare(findChild(search, "searchHeadline").text, "5 matches")
        const row = rowsIn(search).find(r => r.hit.position === at("tensor words"))
        verify(row.match.indexOf("</s> → <b>") > 0, "an arrow between: " + row.match)
        search.replacing = false
    }
    // NV-10: the find bar's matches of one file are not placed in another's text (they were, out
    // of its range, as the editor loaded a shorter file).
    function test_find_marks_go_with_their_file() {
        failOnWarning(/out of range/)
        findOpen("tensor")
        finder.step(-1)
        settle()
        verify(finder.current === finder.matches.length - 1 && finder.matches[finder.current].start > partText.length)
        openFile("part.typ")
        tryVerify(() => finder.matches.length === 1, 2000, "this file's own")
        openFile("main.typ")
        bar.close()
    }
}
