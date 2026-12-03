import QtQuick
import QtQuick.Controls
import Typstuff

// A development build's offer to reload itself, once it has been built again: a click quits as
// usual (saving, pushing) and starts the new build where the window is (DevReloader).
PButton {
    objectName: "reloadButton"
    readonly property var reload: Workspace.reload
    visible: reload.available && reload.ready
    text: "New build · Reload"
    iconName: "refresh"
    onClicked: reload.reload(Workspace.isOpen ? Workspace.folder : "")
    ToolTip.visible: hovered
    ToolTip.delay: 500
    ToolTip.text: "typstuff was built again: reload it, here where you are"
}
