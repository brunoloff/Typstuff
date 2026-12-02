import QtQuick
import QtQuick.Templates as T
import PeerType

// Once, the first time the list button makes a list of a paragraph: a note under the button
// saying how Enter splits an item (remembered in the settings, so it does not come back). It
// takes no keys: typing goes on in the text; a click anywhere or a few seconds put it away.
T.Popup {
    id: hint
    objectName: "listHint"
    // Called after a list command, with whether the cursor was in a list before it.
    function offer(wasList) {
        if (wasList || Workspace.settings.listHintShown)
            return
        Workspace.settings.listHintShown = true
        open()
        away.restart()
    }

    y: parent ? parent.height + 6 : 0
    width: 300
    padding: 10
    focus: false
    closePolicy: T.Popup.CloseOnPressOutside | T.Popup.CloseOnEscape
    background: Card { border.color: Theme.borderStrong }
    contentItem: UiText {
        text: "Enter splits the item at the cursor in two, or starts the next one; Enter on an "
              + "empty item ends the list. Tab and Shift+Tab on the pages indent it."
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        color: Theme.muted
        font.pixelSize: Theme.small
    }
    Timer { id: away; interval: 9000; onTriggered: hint.close() }
}
