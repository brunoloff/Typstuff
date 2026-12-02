import QtQuick
import QtQuick.Layouts
import PeerType

// A new bibliography entry (Insert → New bibliography entry…): its type, key, author, title and
// year, written as BibTeX at the end of the project's .bib file (the one #bibliography reads;
// else one chosen here, made when new, and #bibliography added at the end of the main file).
// Then the citation is typed at the cursor.
PDialog {
    id: dialog
    required property var editor // EditorPane
    readonly property var types: ["article", "book", "inproceedings", "incollection", "phdthesis", "techreport", "misc"]
    property var setup: ({ bibliography: "", bibFiles: [] })
    title: "New bibliography entry"
    subtitle: setup.bibliography !== "" ? "Added to " + setup.bibliography + ", which the document's bibliography reads."
              : "The document has no bibliography yet: the entry goes to the file below, and the list of references to the end of "
                + Workspace.mainFile + "."
    cardWidth: 460

    function fieldsOf() {
        return { type: type.currentText, key: key.text, author: author.text, title: titleField.text, year: year.text }
    }
    function add() {
        const added = Workspace.addBibEntry(fieldsOf(), file.text, editor.path)
        if (added.path === undefined)
            return
        for (const e of added.edits)
            editor.replaceRange(e.start, e.end, e.text)
        const cite = "@" + key.text.trim()
        close()
        // Right after a word, a space first: "see@knuth" would read as one word.
        const space = /\w/.test(editor.textRange(editor.selectionStart - 1, editor.selectionStart)) ? " " : ""
        editor.insertAt(space + cite, space.length + cite.length)
    }
    // Emptied as it shows (opened comes only after the fade in).
    onAboutToShow: {
        setup = Workspace.articleSetup()
        for (const field of [key, author, titleField, year])
            field.text = ""
        type.currentIndex = 0
        file.text = setup.bibFiles.length > 0 ? setup.bibFiles[0] : "refs.bib"
    }
    onOpened: key.forceActiveFocus()

    component Label: UiText { color: Theme.muted; Layout.preferredWidth: 60 }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 12
        rowSpacing: 8
        Label { text: "Type" }
        PComboBox { id: type; objectName: "bibType"; model: dialog.types }
        Label { text: "Key" }
        PTextField { id: key; objectName: "bibKey"; mono: true; Layout.fillWidth: true; placeholderText: "knuth1984"; onAccepted: dialog.add() }
        Label { text: "Author" }
        PTextField { id: author; objectName: "bibAuthor"; Layout.fillWidth: true; placeholderText: "Knuth, Donald E. and Lamport, Leslie"; onAccepted: dialog.add() }
        Label { text: "Title" }
        PTextField { id: titleField; objectName: "bibTitle"; Layout.fillWidth: true; placeholderText: "Literate Programming"; onAccepted: dialog.add() }
        Label { text: "Year" }
        PTextField { id: year; objectName: "bibYear"; Layout.fillWidth: true; placeholderText: "1984"; onAccepted: dialog.add() }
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
