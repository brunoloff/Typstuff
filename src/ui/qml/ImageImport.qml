pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import PeerType

// The figure button's flow: an image chosen (copied into the project when it is outside it),
// then how wide it shows, so that it does not fill a slide edge to edge: small (30%), medium
// (60%, Enter) or the full width. Esc inserts nothing.
Item {
    id: importer
    objectName: "imageImport"
    readonly property alias sizeDialog: sizes // for the app's tests
    // The image's path in the project and its width ("60%").
    signal chosen(string path, string width)
    function open() { files.open() }
    function ask(path) {
        sizes.path = path
        sizes.open()
    }

    FileDialog {
        id: files
        title: "Choose an image for the figure"
        currentFolder: Workspace.folder !== "" ? "file://" + Workspace.folder : ""
        nameFilters: ["Images (*.png *.jpg *.jpeg *.gif *.svg *.webp)"]
        onAccepted: {
            const path = Workspace.importImage(selectedFile)
            if (path !== "")
                importer.ask(path)
        }
    }
    PDialog {
        id: sizes
        objectName: "imageSizeDialog"
        property string path
        title: "How wide?"
        subtitle: path.replace(/^.*\//, "") + ", as a share of the text's width."
        cardWidth: 420
        onOpened: medium.forceActiveFocus()
        function pick(width) {
            close()
            importer.chosen(path, width)
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Item { Layout.fillWidth: true }
            SizeButton { objectName: "imageSmall"; text: "Small"; share: "30%" }
            SizeButton { id: medium; objectName: "imageMedium"; text: "Medium"; share: "60%"; variant: "primary" }
            SizeButton { objectName: "imageFull"; text: "Full width"; share: "100%" }
        }
    }
    component SizeButton: PButton {
        required property string share
        onClicked: sizes.pick(share)
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
    }
}
