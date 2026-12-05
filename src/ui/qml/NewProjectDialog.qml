import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import Typstuff

// A new project: what it starts as (a Typst document, or in a build with LaTeX's engine a LaTeX
// article) and the empty folder it goes in; its main file written there, the project opened.
PDialog {
    id: dialog
    title: "New project"
    subtitle: "Its main file is written into an empty folder (made if it is missing), which then opens."
    readonly property var kinds: Workspace.latexEngine ? ["typst", "latex-article"] : ["typst"]
    onOpened: { error.text = ""; folder.text = ""; folder.forceActiveFocus() }
    UiText { text: "Start with"; color: Theme.muted }
    PComboBox {
        id: kind
        objectName: "projectKind"
        Layout.fillWidth: true
        model: Workspace.latexEngine ? ["A Typst document (main.typ)", "A LaTeX article (main.tex)"] : ["A Typst document (main.typ)"]
    }
    UiText { text: "In"; color: Theme.muted; Layout.topMargin: 6 }
    RowLayout {
        Layout.fillWidth: true
        PTextField {
            id: folder
            objectName: "projectFolder"
            Layout.fillWidth: true
            mono: true
            placeholderText: "~/typstuff/paper"
            onAccepted: create.clicked()
        }
        PButton { text: "Choose…"; onClicked: chooser.open() }
    }
    UiText { id: error; visible: text !== ""; color: Theme.dangerText; font.pixelSize: Theme.small }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 6
        Item { Layout.fillWidth: true }
        PButton { text: "Cancel"; onClicked: dialog.close() }
        PButton {
            id: create
            text: "Create"
            variant: "primary"
            onClicked: {
                const where = folder.text.trim()
                if (where === "")
                    return error.text = "Choose a folder for the project."
                if (Workspace.newProject(where, dialog.kinds[kind.currentIndex]))
                    dialog.close()
                else
                    error.text = Workspace.message
            }
        }
    }
    FolderDialog {
        id: chooser
        title: "A folder for the new project"
        onAccepted: folder.text = decodeURIComponent(selectedFolder.toString().replace(/^file:\/\//, ""))
    }
}
