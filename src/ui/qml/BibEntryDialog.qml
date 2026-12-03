import QtQuick
import QtQuick.Layouts
import PeerType
import "InsertTexts.js" as InsertTexts

// A new bibliography entry (Insert → New bibliography entry…): its type, author, title and year,
// where it appeared (the journal, the proceedings, the publisher, the pages: those its type has),
// and its key, suggested from the first author and the year until one is typed; written as
// BibTeX at the end of the project's .bib file (the one #bibliography reads; else one chosen
// here, made when new, and #bibliography added at the end of the main file). Then the citation
// is typed at the cursor.
PDialog {
    id: dialog
    required property var editor // EditorPane
    readonly property var types: ["article", "book", "inproceedings", "incollection", "phdthesis", "techreport", "misc"]
    property var setup: ({ bibliography: "", bibFiles: [] })
    // The key last suggested: the key follows the author and year while it is that (or empty).
    property string suggested: ""
    readonly property var extra: InsertTexts.bibFieldsOf(type.currentText)
    title: "New bibliography entry"
    subtitle: setup.bibliography !== "" ? "Added to " + setup.bibliography + ", which the document's bibliography reads."
              : "The document has no bibliography yet: the entry goes to the file below, and the list of references to the end of "
                + Workspace.mainFile + "."
    cardWidth: 460

    function fieldsOf() {
        const fields = { type: type.currentText, key: key.text, author: author.text, title: titleField.text, year: year.text }
        for (const name of extra)
            fields[name] = fieldNamed(name).text
        return fields
    }
    function fieldNamed(name) { return { journal: journal, booktitle: booktitle, publisher: publisher, pages: pages }[name] }
    function suggest() {
        if (key.text !== "" && key.text !== suggested)
            return
        suggested = InsertTexts.suggestedKey(author.text, year.text)
        key.text = suggested
    }
    function add() {
        const added = Workspace.addBibEntry(fieldsOf(), file.text, editor.path)
        if (added.path === undefined)
            return
        for (const e of added.edits)
            editor.replaceRange(e.start, e.end, e.text)
        close()
        // At the cursor (which others' edits meanwhile have moved with its text); right after a
        // word, a space first: "see@knuth" would read as one word.
        const at = editor.selectionStart
        const cite = (/\w/.test(editor.textRange(at - 1, at)) ? " " : "") + "@" + key.text.trim()
        editor.insertAt(cite, cite.length)
    }
    // Emptied as it shows (opened comes only after the fade in).
    onAboutToShow: {
        setup = Workspace.articleSetup()
        for (const field of [key, author, titleField, year, journal, booktitle, publisher, pages])
            field.text = ""
        suggested = ""
        type.currentIndex = 0
        file.text = setup.bibFiles.length > 0 ? setup.bibFiles[0] : "refs.bib"
    }
    onOpened: author.forceActiveFocus()

    component Label: UiText { color: Theme.muted; Layout.preferredWidth: 72 }
    component Field: PTextField { Layout.fillWidth: true; onAccepted: dialog.add() }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 12
        rowSpacing: 8
        Label { text: "Type" }
        PComboBox { id: type; objectName: "bibType"; model: dialog.types }
        Label { text: "Author" }
        Field { id: author; objectName: "bibAuthor"; placeholderText: "Knuth, Donald E. and Lamport, Leslie"; onTextChanged: dialog.suggest() }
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
        Field { id: key; objectName: "bibKey"; mono: true; placeholderText: "knuth1984" }
        Label { text: "File"; visible: dialog.setup.bibliography === "" }
        PTextField { id: file; objectName: "bibFile"; mono: true; visible: dialog.setup.bibliography === ""; Layout.fillWidth: true }
    }
    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        PButton { text: "Cancel"; onClicked: dialog.close() }
        PButton { objectName: "bibAdd"; text: "Add and cite"; variant: "primary"; onClicked: dialog.add() }
    }
}
