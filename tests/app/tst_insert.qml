import QtQuick
import QtTest
import PeerType

// ED-25…ED-28, SY-08, NV-15: Insert's article parts, what references read in the completions and the
// palette, new bibliography entries, and speaker notes.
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

    // ED-25: in an article, Insert lists its parts first, the deck's (new slides) after a line.
    function test_insert_menu_puts_the_articles_parts_first() {
        const menu = findChild(win, "insertMenu")
        compare(menu.itemAt(0).text, "Theorem")
        compare(menu.itemAt(menu.count - 1).text, "New slide with a formula")
    }
    // ED-25: theorems, a proof and a numbered equation without any package: they compile, and
    // references to the theorem and the equation read "Theorem 1" and "Equation 1".
    function test_inserts_without_packages() {
        place(after("Some text."))
        win.menuAction("insert-theorem")
        type("All gaps close.")
        verify(text().indexOf("_All gaps close._]") > 0, text())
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
        // The theorem labelled by hand: a reference to it reads as LaTeX's would.
        const end = text().indexOf("_]))") + 4
        editor.replaceRange(end, end, " <thm:gaps>")
        settle()
        compilesClean()
        compare(labelsNow().find(l => l.name === "thm:gaps").reading, "Theorem 1")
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
        verify(text().indexOf("_Some text._]") > 0, text())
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
    // ED-26: Insert → Citation completes the bibliography's keys only, closing the citation.
    function test_citation_completes_bib_keys() {
        setText(doc + "\n#bibliography(\"refs.bib\")\n", 0)
        compilesClean()
        place(after("The end."))
        win.menuAction("insert-citation")
        const popup = editor.completionPopup
        tryVerify(() => popup.visible, 5000, "completions open")
        compare(popup.items[0].label, "knuth")
        verify(popup.items.every(i => i.reading === "Citation"), "only the bibliography's keys: "
               + JSON.stringify(popup.items.map(i => i.label)))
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
        verify(Workspace.message.indexOf("knuth") >= 0, Workspace.message)
        dialog.close()
        Workspace.dismissMessage()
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
