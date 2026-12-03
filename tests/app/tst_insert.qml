import QtQuick
import QtTest
import PeerType

// ED-25…ED-28, ED-30, SY-08, NV-15: Insert's article parts (Tab through them), what references
// read in the completions and the palette, new bibliography entries, and speaker notes.
AppCase {
    name: "Insert"

    readonly property string doc: "#set heading(numbering: \"1.\")\n= Intro <intro>\n\nSome text.\n\n"
        + "#figure(table[x], caption: [Spectral gaps]) <tab:gaps>\n\nThe end.\n"
    function initTestCase() {
        openProject({ "main.typ": doc, "refs.bib": "@book{knuth, title={TAOCP}, author={Knuth, Donald}, year={1968}}\n" })
    }
    function init() {
        setText(doc, 0)
        toSource()
    }

    // Compiled with no errors, the pages showing the text at position.
    function compilesClean() {
        tryVerify(() => Workspace.compileStatus.indexOf("Compiled") === 0 && Workspace.errorCount === 0, 5000,
                  Workspace.compileStatus + " " + JSON.stringify(Workspace.diagnostics))
    }
    SignalSpy { id: labelSpy; target: Workspace; signalName: "labelsReady" }
    function labelsNow() {
        labelSpy.clear()
        Workspace.requestLabels()
        labelSpy.wait(3000)
        return labelSpy.signalArguments[0][0]
    }

    // ED-25: in an article, Insert lists only its parts: no new slides, no speaker note.
    function test_insert_menu_puts_the_articles_parts_first() {
        const menu = findChild(win, "insertMenu")
        compare(menu.itemAt(0).text, "Theorem")
        compare(menu.itemAt(menu.count - 1).text, "New bibliography entry\u2026")
        for (let i = 0; i < menu.count; ++i)
            verify(!/slide|note/i.test(menu.itemAt(i).text ?? ""), "a deck's: " + menu.itemAt(i).text)
    }
    // ED-25: the menu's items, made again for the project, are made in its list of rows (not
    // outside any scene, which Qt warned of).
    function test_insert_menu_items_are_made_in_the_menu() {
        failOnWarning(/not placed in the graphics scene/)
        const menu = findChild(win, "insertMenu")
        menu.fill()
        compare(menu.itemAt(0).text, "Theorem")
        verify(menu.itemAt(0).parent !== null, "in the menu's list")
    }
    // ED-30: Tab goes through an insert's places: a project's theorem's statement (its name
    // parameter left out: no `name: none`), then out of it; then Tab is a tab again.
    function test_tab_through_the_projects_theorem() {
        setText("#let theorem(name: none, body) = block[*Theorem.* #if name != none [(#name)] #body]\n\nText.\n", 0)
        place(text().length)
        win.menuAction("insert-theorem")
        typeRaw("All of it.")
        keyClick(Qt.Key_Tab)
        typeRaw("X")
        verify(text().indexOf("#theorem[All of it.]X") > 0, JSON.stringify(text()))
        keyClick(Qt.Key_Tab)
        verify(text().indexOf("]X\t") > 0, "no place left: a tab " + JSON.stringify(text()))
    }
    // ED-25: a block insert never splits a heading or a paragraph: on a heading's line it goes
    // on a line of its own after it, from inside a paragraph after the paragraph.
    function test_block_inserts_go_after_the_heading_or_the_paragraph() {
        place(at("Intro", 2))
        win.menuAction("insert-proof")
        typeRaw("P.")
        verify(text().indexOf("= Intro <intro>\n\n#block(width: 100%)[_Proof._ P.") > 0, JSON.stringify(text()))
        compilesClean()
        setText(doc, 0)
        place(at("text."))
        win.menuAction("insert-definition")
        verify(text().indexOf("Some text.\n\n#figure(kind: \"definition\"") > 0, "after the paragraph: " + JSON.stringify(text()))
        compilesClean()
    }
    // ED-25: a numbered equation is part of a sentence: it goes at the cursor (at the end of the
    // word the cursor is in), spaces keeping it apart from the words; on a heading, after it.
    function test_a_numbered_equation_stays_in_its_sentence() {
        place(at("text.", 2))
        win.menuAction("insert-equation")
        typeRaw("x = y")
        verify(text().indexOf("Some text $ x = y $ <eq-1>.\n") > 0 || text().indexOf("Some text #[#set math.equation(numbering: \"(1)\"); $ x = y $ <eq-1>].\n") > 0,
               "in the sentence, the word whole: " + JSON.stringify(text()))
        compilesClean()
        setText(doc, 0)
        place(at("Intro", 2))
        win.menuAction("insert-equation")
        verify(/= Intro <intro>\n\n#\[#set math\.equation/.test(text()), "on a heading: after it " + JSON.stringify(text()))
    }
    // ED-30: a proof's statement, then out of it.
    function test_tab_out_of_a_proof() {
        place(after("Some text."))
        win.menuAction("insert-proof")
        typeRaw("Easy.")
        keyClick(Qt.Key_Tab)
        typeRaw("Y")
        verify(/Easy\. #h\(1fr\) \$square\$\]Y/.test(text()), JSON.stringify(text()))
    }
    // ED-30: the toolbar's table: Tab to the next cell, row by row, then out of the table.
    function test_tab_through_a_tables_cells() {
        place(after("The end."))
        const grid = findChild(win.contentItem, "tableGrid")
        grid.openFor()
        grid.choose(2, 2)
        grid.insert()
        for (const cell of ["a", "b", "c", "d"]) {
            typeRaw(cell)
            keyClick(Qt.Key_Tab)
        }
        typeRaw("Z")
        verify(text().indexOf("  [a], [b],\n  [c], [d],\n)Z") > 0, JSON.stringify(text()))
    }
    // ED-25: theorems, a proof and a numbered equation without any package: they compile, and
    // references to the theorem and the equation read "Theorem 1" and "Equation 1".
    function test_inserts_without_packages() {
        place(after("Some text."))
        win.menuAction("insert-theorem")
        type("All gaps close.")
        verify(text().indexOf("#emph[All gaps close.]])) <thm:1>") > 0, text())
        place(text().length)
        win.menuAction("insert-proof")
        type("Obvious.")
        place(text().length)
        win.menuAction("insert-equation")
        type("a = b")
        verify(text().indexOf("$ a = b $ <eq-1>") > 0, text())
        compilesClean()
        const eq = labelsNow().find(l => l.name === "eq-1")
        compare(eq.reading, "Equation 1")
        // The theorem's label: a reference to it reads as LaTeX's would.
        compare(labelsNow().find(l => l.name === "thm:1").reading, "Theorem 1")
    }
    // ED-25: a project with its own theorem functions gets calls of them.
    function test_the_projects_own_theorem_function() {
        setText("#let theorem(body) = block[*Theorem.* #body]\n\nText.\n", 0)
        place(text().length)
        win.menuAction("insert-theorem")
        type("Mine.")
        verify(text().endsWith("#theorem[Mine.]\n") || text().indexOf("#theorem[Mine.]") > 0, JSON.stringify(text()))
        compilesClean()
    }
    // ED-25: a project's helpers as defs.typ has them: its theorem (a block) called as it is, with
    // no label; a lemma, which it has no function for, a figure of its kind with a label Tab goes
    // to, named "Lemma" in the outline; no "__" (an empty emphasis warns).
    function test_the_projects_helpers_with_their_parameters() {
        setText("#let theorem(name: none, body) = block[*Theorem.* #if name != none [(#name)] #body]\n"
                + "#let proof(body) = block[_Proof._ #body]\n\nText.\n", 0)
        place(text().length)
        win.menuAction("insert-theorem")
        type("Mine.")
        verify(text().indexOf("#theorem[Mine.]") > 0 && text().indexOf("<thm:") < 0, "no label: " + JSON.stringify(text()))
        place(text().length)
        win.menuAction("insert-lemma")
        settle()
        compare(Workspace.diagnostics.length, 0, "no warning for an empty statement: " + JSON.stringify(Workspace.diagnostics))
        type("Small.")
        keyClick(Qt.Key_Tab)
        typeRaw("small")
        verify(text().indexOf("#emph[Small.]])) <lem:small>") > 0, JSON.stringify(text()))
        compilesClean()
        compare(labelsNow().find(l => l.name === "lem:small").reading, "Lemma 1")
        tryVerify(() => Workspace.outline.some(e => e.kind === "figure" && e.text === "Lemma"), 3000,
                  JSON.stringify(Workspace.outline.filter(e => e.kind === "figure")))
    }
    // ED-25: the palette's Insert section runs them; a selection goes inside.
    function test_palette_insert_with_a_selection() {
        editor.select(at("Some text."), after("Some text."))
        press(Qt.Key_K, Qt.ControlModifier)
        const palette = win.paletteItem
        tryVerify(() => palette.visible, 2000)
        typeRaw("lemma")
        palette.refresh()
        const item = palette.results.find(r => r.group === "Insert" && r.text === "Lemma")
        verify(item !== undefined, JSON.stringify(palette.results))
        palette.choose(item)
        settle()
        verify(text().indexOf("#emph[Some text.]") > 0, text())
        compilesClean()
    }
    // SY-08: completions of @ say what each reference reads; .bib keys say "Citation".
    function test_reference_completions_say_what_they_read() {
        compilesClean()
        place(after("The end."))
        editor.insertReference()
        const popup = editor.completionPopup
        tryVerify(() => popup.visible, 5000, "completions open")
        const gaps = popup.items.find(i => i.label === "tab:gaps")
        compare(gaps.reading, "Table 1")
        compare(popup.items.find(i => i.label === "intro").reading, "Section 1")
        keyClick(Qt.Key_Escape)
    }
    // ED-26, SY-08: Insert → Citation completes the bibliography's keys only (each with its
    // authors and year, and its title), closing the citation.
    function test_citation_completes_bib_keys() {
        setText(doc + "\n#bibliography(\"refs.bib\")\n", 0)
        compilesClean()
        place(after("The end."))
        win.menuAction("insert-citation")
        const popup = editor.completionPopup
        tryVerify(() => popup.visible, 5000, "completions open")
        compare(popup.items[0].label, "knuth")
        verify(popup.items.every(i => i.reading === "Knuth 1968"), "only the bibliography's keys: "
               + JSON.stringify(popup.items.map(i => i.label + " " + i.reading)))
        compare(popup.items[0].detail, "TAOCP", "its title")
        keyClick(Qt.Key_Return)
        settle()
        verify(text().indexOf("The end.#cite(<knuth>)") > 0, text())
        compilesClean()
    }
    // ED-27: a new entry goes to the .bib file and is cited; with no #bibliography yet, one is
    // added at the end of the main file. A key in use is refused.
    function test_new_bibliography_entry() {
        place(after("The end."))
        win.menuAction("insert-bib-entry")
        const dialog = findChild(win.contentItem, "formatBar").inserts.bibDialog // the main window's
        tryVerify(() => dialog.visible, 2000)
        findChild(dialog.contentItem, "bibKey").text = "loff26"
        findChild(dialog.contentItem, "bibAuthor").text = "Loff, Bruno"
        findChild(dialog.contentItem, "bibTitle").text = "Gaps"
        findChild(dialog.contentItem, "bibYear").text = "2026"
        dialog.add()
        settle()
        verify(!dialog.visible, "added: " + Workspace.message)
        const entry = Workspace.bibEntries().find(e => e.key === "loff26")
        compare(entry.title, "Gaps")
        compare(entry.path, "refs.bib")
        verify(text().indexOf("The end.@loff26") > 0, JSON.stringify(text()))
        verify(text().endsWith("#bibliography(\"refs.bib\")\n"), JSON.stringify(text().slice(-40)))
        compilesClean()
        win.menuAction("insert-bib-entry")
        tryVerify(() => dialog.visible, 2000)
        findChild(dialog.contentItem, "bibKey").text = "knuth"
        dialog.add()
        verify(dialog.visible, "a key in use is refused")
        verify(findChild(dialog.contentItem, "bibKey").invalid, "marked")
        verify(findChild(dialog.contentItem, "bibKeyWhy").text.indexOf("refs.bib") >= 0, "said where it is")
        dialog.close()
    }
    // ED-27: from the palette, with the cursor before a footnote's "]": the entry's key follows
    // its author and year, an article asks for its journal and pages, and the citation goes
    // where the cursor was, inside the footnote, a space before it after a word.
    function test_new_entry_cited_inside_a_footnote() {
        setText(doc + "\nA claim.#footnote[Shown by]\n\n#bibliography(\"refs.bib\")\n", 0)
        compilesClean()
        place(after("Shown by"))
        press(Qt.Key_K, Qt.ControlModifier)
        const palette = win.paletteItem
        tryVerify(() => palette.visible, 2000)
        typeRaw("bib")
        palette.refresh()
        palette.choose(palette.results.find(r => r.group === "Insert"))
        const dialog = findChild(win.contentItem, "formatBar").inserts.bibDialog
        tryVerify(() => dialog.opened && findChild(dialog.contentItem, "bibAuthor").activeFocus, 2000, "the author first")
        typeRaw("Aldous, David and Diaconis, Persi")
        const key = findChild(dialog.contentItem, "bibKey")
        compare(key.text, "aldous")
        findChild(dialog.contentItem, "bibYear").text = "1986"
        compare(key.text, "aldous1986", "the key follows the author and year")
        verify(findChild(dialog.contentItem, "bibJournal").visible && !findChild(dialog.contentItem, "bibPublisher").visible)
        findChild(dialog.contentItem, "bibJournal").text = "Amer. Math. Monthly"
        findChild(dialog.contentItem, "bibTitle").text = "Shuffling cards"
        mouseClick(findChild(dialog.contentItem, "bibAdd"))
        tryVerify(() => !dialog.visible, 2000, "added: " + Workspace.message)
        verify(text().indexOf("#footnote[Shown by @aldous1986]") > 0, JSON.stringify(text()))
        compare(Workspace.bibEntries().find(e => e.key === "aldous1986").title, "Shuffling cards")
        verify(Workspace.save())
        verify(AppTest.readFile(folder, "refs.bib").indexOf("journal = {Amer. Math. Monthly}") > 0)
        // A key typed is kept; after "(" no space.
        place(after("A claim."))
        editor.replaceRange(cursor(), cursor(), "(")
        win.menuAction("insert-bib-entry")
        tryVerify(() => dialog.opened, 2000)
        key.text = "mine"
        findChild(dialog.contentItem, "bibAuthor").text = "Other, Al"
        compare(key.text, "mine", "a key typed is not replaced")
        dialog.add()
        tryVerify(() => !dialog.visible, 2000, Workspace.message)
        verify(text().indexOf("A claim.(@mine#footnote") > 0, JSON.stringify(text()))
    }
    // NV-15: in an article the palette has no deck's inserts or slide commands; a query that
    // names an insert ("proof") puts the inserts first, before a heading of that name.
    function paletteFor(query) {
        press(Qt.Key_K, Qt.ControlModifier)
        const palette = win.paletteItem
        tryVerify(() => palette.visible, 2000)
        typeRaw(query)
        palette.refresh()
        const results = palette.results
        keyClick(Qt.Key_Escape)
        return results
    }
    function test_palette_in_an_article() {
        setText("= Proof of the bound\n\nText.\n", 0)
        compilesClean()
        for (const q of ["slide", "note"]) {
            const results = paletteFor(q)
            verify(!results.some(r => /^(New slide|Slide:|Speaker note|Next slide|Previous slide)/.test(r.text)),
                   q + ": " + JSON.stringify(results.map(r => r.text)))
        }
        const results = paletteFor("proof")
        compare(results[0].group, "Insert", JSON.stringify(results.map(r => r.group + ":" + r.text)))
        verify(results.some(r => r.group === "Headings"), "the heading too")
    }
    // NV-15: the palette's labels say what they mark.
    function test_palette_labels_say_what_they_mark() {
        compilesClean()
        press(Qt.Key_K, Qt.ControlModifier)
        const palette = win.paletteItem
        tryVerify(() => palette.visible, 2000)
        typeRaw("Spectral")
        tryVerify(() => { palette.refresh(); return palette.results.some(r => r.text === "<tab:gaps>") }, 3000,
                  "found by its caption: " + JSON.stringify(palette.results))
        compare(palette.results.find(r => r.text === "<tab:gaps>").note, "Table 1: Spectral gaps")
        keyClick(Qt.Key_Escape)
    }
    // ED-28: a speaker note on a line of its own after the cursor's line.
    function test_speaker_note() {
        place(at("Some text.") + 2)
        win.menuAction("insert-note")
        type("say hi")
        verify(text().indexOf("Some text.\n// NOTE: say hi\n") > 0, JSON.stringify(text()))
        place(text().indexOf("\n\n#figure") + 1) // an empty line: the note on it
        win.menuAction("insert-note")
        verify(text().indexOf("say hi\n// NOTE: \n#figure") > 0, JSON.stringify(text()))
    }
}
