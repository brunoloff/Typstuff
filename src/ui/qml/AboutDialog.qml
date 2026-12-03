import QtQuick
import QtQuick.Layouts
import Typstuff

PDialog {
    id: dialog
    title: "About typstuff"
    cardWidth: 400
    Logo { inkHeight: 28; Layout.topMargin: 4 }
    UiText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        color: Theme.muted
        text: "Write Typst together, peer to peer. Your projects stay plain git repositories."
    }
    UpdateStatus { Layout.fillWidth: true }
    UiText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        color: Theme.muted
        font.pixelSize: Theme.small
        text: "Typst 0.15.1 (Apache-2.0), Yrs, p2p-discovery-connect and Qt. Inter and JetBrains Mono (OFL) and Tabler icons (MIT)."
    }
    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        PButton { text: "Done"; onClicked: dialog.close() }
    }
}
