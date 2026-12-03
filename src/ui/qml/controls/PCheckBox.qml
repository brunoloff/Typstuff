import QtQuick
import QtQuick.Templates as T
import Typstuff

T.CheckBox {
    id: box
    implicitHeight: Math.max(24, label.implicitHeight) // a long label wraps where it must
    implicitWidth: indicator.width + 8 + label.implicitWidth
    spacing: 8
    indicator: Rectangle {
        width: 16; height: 16; radius: 4
        y: Math.min((box.height - height) / 2, 4) // by the first line of a wrapped label
        color: box.checked ? Theme.ink : Theme.surface
        border.width: box.checked ? 0 : 1
        border.color: Theme.borderStrong
        Icon { anchors.centerIn: parent; visible: box.checked; name: "check"; size: 12; color: Theme.surface }
    }
    contentItem: UiText { id: label; leftPadding: 24; text: box.text; verticalAlignment: Text.AlignVCenter; wrapMode: Text.Wrap; elide: Text.ElideNone }
}
