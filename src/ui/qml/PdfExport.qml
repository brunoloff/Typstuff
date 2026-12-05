import QtQuick
import QtQuick.Dialogs
import Typstuff

// Export PDF (Ctrl+E): where to write it, in the project's folder at the file exported to last
// (this session, this project), else named after the main file (main.pdf). Once written, a
// toast says so, with its pages, and offers to open it or its folder.
FileDialog {
    id: dialog
    required property var editor // EditorPane, for the toast
    // What opens a file or a folder in the system's programs (the app's tests put their own in).
    property var opener: url => Qt.openUrlExternally(url)
    property string lastFile: ""

    title: "Export as PDF"
    fileMode: FileDialog.SaveFile
    nameFilters: ["PDF files (*.pdf)"]
    defaultSuffix: "pdf"
    // Not wherever the app was started.
    currentFolder: Workspace.folder !== "" ? "file://" + Workspace.folder : ""
    selectedFile: lastFile !== "" ? lastFile
                  : Workspace.folder !== "" ? "file://" + Workspace.folder + "/"
                                            + Workspace.mainFile.replace(/^.*\//, "").replace(/\.[^.]*$/, "") + ".pdf" : ""
    onAccepted: Workspace.exportPdf(selectedFile)

    // "Exported main.pdf (31 pages)", with Open and Show in folder.
    function exported(path, pages) {
        const file = "file://" + path
        const folder = "file://" + path.replace(/\/[^/]*$/, "")
        editor.showToast("Exported " + path.replace(/^.*\//, "") + " (" + pages + (pages === 1 ? " page)" : " pages)"),
                         [{ text: "Open", run: () => dialog.opener(file) },
                          { text: "Show in folder", run: () => dialog.opener(folder) }])
    }

    readonly property Connections workspace: Connections {
        target: Workspace
        function onPdfExported(path, pages) {
            Workspace.rescanFolder() // one exported into the project shows in the Files panel
            dialog.exported(path, pages)
            dialog.lastFile = "file://" + path
        }
        function onOpened() { dialog.lastFile = "" }
    }
}
