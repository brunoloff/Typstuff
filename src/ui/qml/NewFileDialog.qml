import QtQuick
import QtQuick.Layouts
import Typstuff

// A new file, or with makeFolder a new folder, inside folder ("" for the project's top).
PDialog {
    id: dialog
    property string folder: ""
    property bool makeFolder: false
    signal created(string path)
    title: makeFolder ? "New folder" : "New file"
    subtitle: (folder !== "" ? "In " + folder + "/. " : "")
              + (makeFolder ? "Folders hold the project's files; one with nothing in it yet is not saved in git."
                            : "A " + (extension === "tex" ? "LaTeX" : "Typst") + " file, or a .bib, .csv or other text file the document reads.")
    // The extension a name typed without one gets: the document's language's, or the other one
    // chosen beside the name (in a build with LaTeX's engine).
    property string extension: Workspace.language.extension
    cardWidth: 400
    // Opens for a new file or folder inside folder.
    function openIn(where, folderMode) {
        folder = where
        makeFolder = folderMode
        open()
    }
    onOpened: { name.text = ""; extension = Workspace.language.extension; name.forceActiveFocus() }
    RowLayout {
        Layout.fillWidth: true
        PTextField {
            id: name
            Layout.fillWidth: true
            placeholderText: dialog.makeFolder ? "figures" : "introduction." + dialog.extension
            onAccepted: create.clicked()
        }
        PComboBox {
            objectName: "newFileExtension"
            visible: !dialog.makeFolder && Workspace.latexEngine
            implicitWidth: 76
            model: [".typ", ".tex"]
            currentIndex: dialog.extension === "tex" ? 1 : 0
            onActivated: index => dialog.extension = index === 1 ? "tex" : "typ"
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        PButton { text: "Cancel"; onClicked: dialog.close() }
        PButton {
            id: create
            text: "Create"
            variant: "primary"
            onClicked: {
                const typed = name.text.trim()
                if (typed === "")
                    return
                const inside = (dialog.folder !== "" ? dialog.folder + "/" : "") + typed
                const path = dialog.makeFolder || typed.indexOf(".") >= 0 ? inside : inside + "." + dialog.extension
                if (dialog.makeFolder ? Workspace.newFolder(path) : Workspace.newFile(path)) {
                    dialog.created(path)
                    dialog.close()
                }
            }
        }
    }
}
