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
        text: "Write " + (Workspace.latexEngine ? "Typst or LaTeX" : "Typst") + " together, peer to peer. Your projects stay plain git repositories."
    }
    UpdateStatus { Layout.fillWidth: true }
    UiText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        color: Theme.muted
        font.pixelSize: Theme.small
        text: "Typst 0.15.1 (Apache-2.0), " + (Workspace.latexEngine ? "PhiTeX (AGPL-3.0), " : "")
              + "Yrs, p2p-discovery-connect and Qt. Inter and JetBrains Mono (OFL) and Tabler icons (MIT)."
    }
    // The licence: a build with LaTeX's engine is PhiTeX's, the AGPL, as a whole; its source told.
    UiText {
        objectName: "licence"
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        color: Theme.muted
        font.pixelSize: Theme.small
        textFormat: Text.StyledText
        linkColor: Theme.accent
        text: (Workspace.latexEngine
               ? "This build includes PhiTeX, so it is licensed as a whole under the GNU Affero General Public License 3.0 "
                 + "(typstuff's own files are MIT): you may share and change it under the AGPL's terms. "
               : "typstuff is licensed under the MIT License. ")
              + "Its source: <a href=\"" + Workspace.sourceUrl + "\">" + Workspace.sourceUrl.replace("https://", "") + "</a>"
        onLinkActivated: link => Qt.openUrlExternally(link)
        HoverHandler { cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor }
    }
    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        PButton { text: "Done"; onClicked: dialog.close() }
    }
}
