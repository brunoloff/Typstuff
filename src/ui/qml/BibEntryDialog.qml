pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Typstuff
import "InsertTexts.js" as InsertTexts
import "LatexInserts.js" as LatexInserts

// A new bibliography entry (Insert → New bibliography entry…): its type, author, title and year,
// where it appeared (the journal, the proceedings, the publisher, the pages: those its type has),
// and its key, suggested from the first author and the year until one is typed (shown in the
// empty key field, and used when none is typed); written as BibTeX at the end of the project's
// .bib file (the one #bibliography reads; else one chosen here, made when new, and #bibliography
// added at the end of the main file). Then the citation is typed at the cursor, unless that is
// in math or code (`@key` there is not a citation). A field refused is marked where it is, with
// why under it. The toast that says what was done has Undo for all of it: the entry is in
// another file, which the editor's Ctrl+Z does not reach.
PDialog {
    id: dialog
    required property var editor // EditorPane
    readonly property var types: ["article", "book", "inproceedings", "incollection", "phdthesis", "techreport", "misc"]
    property var setup: ({ bibliography: "", bibFiles: [] })
    // The key last suggested: the key follows the author and year while it is that (or empty).
    property string suggested: ""
    readonly property string suggestion: InsertTexts.suggestedKey(author.text, year.text)
    readonly property var extra: InsertTexts.bibFieldsOf(type.currentText)
    // The field refused ("author", "key", "file", or "") and why.
    property string wrong: ""
    property string wrongWhy: ""
    title: "New bibliography entry"
    subtitle: setup.bibliography !== "" ? "Added to " + setup.bibliography + ", which the document's bibliography reads."
              : "The document has no bibliography yet: the entry goes to the file below, and the list of references to the end of "
                + Workspace.mainFile + "."
    cardWidth: 460

    function keyNow() { return key.text.trim() !== "" ? key.text.trim() : suggestion }
    function fieldsOf() {
        const fields = { type: type.currentText, key: keyNow(), author: author.text, title: titleField.text, year: year.text }
        for (const name of extra)
            fields[name] = fieldNamed(name).text
        return fields
    }
    function fieldNamed(name) { return { journal: journal, booktitle: booktitle, publisher: publisher, pages: pages }[name] }
    function suggest() {
        if (key.text !== "" && key.text !== suggested)
            return
        suggested = InsertTexts.suggestedKey(author.text, year.text) // `suggestion` may not have followed yet
        key.text = suggested
    }
    function add() {
        const added = Workspace.addBibEntry(fieldsOf(), file.text, editor.path)
        if (added.error !== undefined) {
            const field = { author: author, key: key, file: file }[added.field]
            wrong = added.field
            wrongWhy = added.error
            field?.forceActiveFocus()
            return
        }
        for (const e of added.edits)
            editor.replaceRange(e.start, e.end, e.text)
        close()
        cite(keyNow(), added)
    }
    // At the cursor (which others' edits meanwhile have moved with its text), apart from the
    // words around it; then said, with Undo.
    function cite(name, added) {
        const why = InsertTexts.notCitedIn(editor.styles.mode ?? "markup")
        let citation = null
        if (why === "") {
            const at = editor.selectionStart
            const between = editor.language.id === "latex" ? LatexInserts.citeBetween : InsertTexts.citeBetween
            const text = between(editor.textRange(at - 1, at), editor.textRange(at, at + 1), name)
            editor.insertAt(text, text.length)
            citation = { start: at, text: text }
        }
        editor.showToast(why === "" ? "Cited " + name + ", added to " + added.path
                                    : "Added " + name + " to " + added.path + " — not cited: " + why,
                         [{ text: "Undo", run: () => undo(added, citation) }])
    }
    // The citation and the editor's edits taken out where they still are, last first, then
    // the other files' (Workspace.takeBack).
    function undo(added, citation) {
        const own = added.edits.map(e => ({ start: e.start, text: e.text }))
        if (citation)
            own.push(citation)
        for (const e of own.reverse())
            if (editor.textRange(e.start, e.start + e.text.length) === e.text)
                editor.replaceRange(e.start, e.start + e.text.length, "")
        Workspace.takeBack(added.elsewhere)
    }
    // Emptied as it shows (opened comes only after the fade in), the author ready for typing
    // from the start: keys typed during the fade in go there.
    onAboutToShow: {
        setup = Workspace.articleSetup()
        for (const field of [key, author, titleField, year, journal, booktitle, publisher, pages])
            field.text = ""
        suggested = ""
        wrong = ""
        type.currentIndex = 0
        file.text = setup.bibFiles.length > 0 ? setup.bibFiles[0] : "refs.bib"
        author.forceActiveFocus()
    }
    onOpened: author.forceActiveFocus()

    component Label: UiText { color: Theme.muted; Layout.preferredWidth: 72 }
    component Field: PTextField { Layout.fillWidth: true; onAccepted: dialog.add() }
    // Why the field above was refused, under it.
    component Why: UiText {
        required property string field
        visible: dialog.wrong === field
        text: dialog.wrongWhy
        color: Theme.dangerText
        font.pixelSize: Theme.small
        Layout.columnSpan: 2
        Layout.fillWidth: true
        leftPadding: 72 + 12 // under the fields
        wrapMode: Text.Wrap
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 12
        rowSpacing: 8
        Label { text: "Type" }
        PComboBox { id: type; objectName: "bibType"; model: dialog.types }
        Label { text: "Author" }
        Field {
            id: author; objectName: "bibAuthor"; placeholderText: "Knuth, Donald E. and Lamport, Leslie"; invalid: dialog.wrong === "author"
            onTextChanged: { dialog.suggest(); if (dialog.wrong === "author" && text !== "") dialog.wrong = "" }
        }
        Why { objectName: "bibAuthorWhy"; field: "author" }
        Label { text: "Title" }
        Field { id: titleField; objectName: "bibTitle"; placeholderText: "Literate Programming" }
        Label { text: "Year" }
        Field { id: year; objectName: "bibYear"; placeholderText: "1984"; onTextChanged: dialog.suggest() }
        Label { text: "Journal"; visible: journal.visible }
        Field { id: journal; objectName: "bibJournal"; visible: dialog.extra.indexOf("journal") >= 0; placeholderText: "The Computer Journal" }
        Label { text: "In"; visible: booktitle.visible }
        Field { id: booktitle; objectName: "bibBooktitle"; visible: dialog.extra.indexOf("booktitle") >= 0; placeholderText: "Proceedings of FOCS 1979" }
        Label { text: "Publisher"; visible: publisher.visible }
        Field { id: publisher; objectName: "bibPublisher"; visible: dialog.extra.indexOf("publisher") >= 0; placeholderText: "Addison-Wesley" }
        Label { text: "Pages"; visible: pages.visible }
        Field { id: pages; objectName: "bibPages"; visible: dialog.extra.indexOf("pages") >= 0; placeholderText: "97–111" }
        Label { text: "Key" }
        Field {
            id: key; objectName: "bibKey"; mono: true; placeholderText: dialog.suggestion || "knuth1984"; invalid: dialog.wrong === "key"
            onTextChanged: if (dialog.wrong === "key") dialog.wrong = ""
        }
        Why { objectName: "bibKeyWhy"; field: "key" }
        Label { text: "File"; visible: dialog.setup.bibliography === "" }
        PTextField {
            id: file; objectName: "bibFile"; mono: true; visible: dialog.setup.bibliography === ""; Layout.fillWidth: true; invalid: dialog.wrong === "file"
            onTextChanged: if (dialog.wrong === "file") dialog.wrong = ""
        }
        Why { objectName: "bibFileWhy"; field: "file" }
    }
    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        PButton { text: "Cancel"; onClicked: dialog.close() }
        PButton { objectName: "bibAdd"; text: "Add and cite"; variant: "primary"; onClicked: dialog.add() }
    }
}
