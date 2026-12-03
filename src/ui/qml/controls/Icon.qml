import QtQuick
import Typstuff

// A Tabler outline icon by name ("files", "gitBranch"; see Icons.qml).
Text {
    property string name
    property int size: 16
    text: Icons[name] ?? ""
    font.family: Theme.iconFont
    font.pixelSize: size
    color: Theme.ink
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
    Accessible.ignored: true
}
