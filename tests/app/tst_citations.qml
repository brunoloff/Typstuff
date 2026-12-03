import QtQuick
import QtTest
import Typstuff

// ED-27, SY-11: a new bibliography entry and its citation (not in math, apart from the words
// around it, with Undo for both, its form's refusals marked where they are), and "@" typed in
// the source asking for the references.
AppCase {
    name: "Citations"

    readonly property string doc: "= Intro <intro>\n\nSome text.\n\n$ x = 1 $ <eq:one>\n\nThe end.\n"
    readonly property var dialog: win ? findChild(win.contentItem, "formatBar").inserts.bibDialog : null

    function initTestCase() { openProject({ "main.typ": doc, "refs.bib": "@book{knuth, title={TAOCP}, author={Knuth, Donald}, year={1968}}\n" }) }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        if (dialog.visible)
            dialog.close()
        setText(doc, 0)
        toSource()
    }
    function field(name) { return findChild(dialog.contentItem, name) }
    function toast() { return findChild(editor, "toast") }
    // The dialog opened at the cursor (styles read there first), the entry filled in.
    function openAt(position) {
        place(position)
        tryVerify(() => editor.styles.mode !== undefined, 2000)
        win.menuAction("insert-bib-entry")
        tryVerify(() => dialog.opened, 2000)
    }
    function fill(author, year) {
        field("bibAuthor").text = author
        field("bibTitle").text = "A title"
        field("bibYear").text = year
    }
    function keys() { return Workspace.bibEntries().map(e => e.key) }

    // In display math the entry is added but not cited: "@doe2020binom" would be no citation.
    function test_not_cited_in_math() {
        place(at("x = 1"))
        tryVerify(() => editor.styles.mode === "math", 2000, "in math")
        openAt(at("x = 1"))
        fill("Doe, Jane", "2020")
        dialog.add()
        tryVerify(() => !dialog.visible, 2000)
        verify(text().indexOf("@doe2020") < 0, "not cited: " + JSON.stringify(text()))
        verify(keys().indexOf("doe2020") >= 0, "added: " + keys())
        compare(toast().text, "Added doe2020 to refs.bib — not cited: the cursor is in math")
    }
    // Before a word, a space after the citation: "@doe2020text" would be another key.
    function test_cited_apart_from_a_word() {
        openAt(at("text."))
        fill("Poe, Ed", "2021")
        dialog.add()
        tryVerify(() => !dialog.visible, 2000)
        verify(text().indexOf("Some @poe2021 text.") >= 0, JSON.stringify(text()))
        compare(toast().text, "Cited poe2021, added to refs.bib")
    }
    // Undo in the toast takes back the citation, the entry and the #bibliography added.
    function test_undo_takes_back_both() {
        openAt(after("The end."))
        fill("Roe, Ann", "1999")
        dialog.add()
        tryVerify(() => !dialog.visible, 2000)
        verify(text().indexOf("The end.@roe1999") >= 0 && text().indexOf("#bibliography") > 0, JSON.stringify(text()))
        verify(keys().indexOf("roe1999") >= 0)
        compare(toast().actions[0].text, "Undo")
        toast().actions[0].run()
        settle()
        compare(text(), doc)
        verify(keys().indexOf("roe1999") < 0, "the entry taken back: " + keys())
    }
    // A refusal marks its field, with why under it, and no toast; typing there clears it.
    function test_refusals_are_marked_in_place() {
        openAt(after("The end."))
        Workspace.dismissMessage()
        dialog.add()
        verify(dialog.visible, "nothing to add")
        verify(field("bibAuthor").invalid, "the author is asked for")
        verify(field("bibAuthorWhy").visible && field("bibAuthorWhy").text !== "", "why, under it")
        compare(Workspace.message, "", "no toast")
        field("bibAuthor").text = "Knuth, Donald"
        verify(!field("bibAuthor").invalid)
        field("bibKey").text = "knuth"
        dialog.add()
        verify(dialog.visible && field("bibKey").invalid, "a key in use")
        verify(field("bibKeyWhy").text.indexOf("refs.bib") >= 0, field("bibKeyWhy").text)
        field("bibKey").text = "two words"
        dialog.add()
        verify(field("bibKey").invalid && !field("bibAuthor").invalid)
        dialog.close()
    }
    // Typing at once (during the fade in) goes into the author; the key follows it, shown in the
    // empty key field and used when none is typed.
    function test_the_key_from_the_first_keys() {
        place(after("The end."))
        win.menuAction("insert-bib-entry")
        typeRaw("Lovasz, Laszlo")
        compare(field("bibAuthor").text, "Lovasz, Laszlo")
        compare(field("bibKey").text, "lovasz")
        field("bibYear").text = "1993"
        compare(field("bibKey").text, "lovasz1993")
        field("bibKey").text = ""
        compare(field("bibKey").placeholderText, "lovasz1993", "the key it would be")
        dialog.add()
        tryVerify(() => !dialog.visible, 2000)
        verify(text().indexOf("@lovasz1993") > 0, JSON.stringify(text()))
    }

    // SY-11: "@" at a word's start in markup opens the references, narrowed as typed ("eq:" too);
    // not in math, nor in an address.
    function test_at_asks_for_references() {
        tryVerify(() => Workspace.compileStatus.indexOf("Compiled") === 0, 5000)
        const popup = editor.completionPopup
        place(after("Some text."))
        typeRaw(" see @")
        tryVerify(() => popup.visible, 3000, "the references")
        verify(popup.items.some(i => i.label === "intro"), JSON.stringify(popup.items.map(i => i.label)))
        typeRaw("eq:")
        verify(popup.visible && popup.items.every(i => i.label.startsWith("eq")), JSON.stringify(popup.items.map(i => i.label)))
        keyClick(Qt.Key_Escape)
        place(after("Some text."))
        typeRaw(" a@")
        settle(300)
        verify(!popup.visible, "an address")
        place(at("= 1 $"))
        tryVerify(() => editor.styles.mode === "math", 2000, "in math")
        typeRaw("@")
        settle(300)
        verify(!popup.visible, "not in math")
    }
}
