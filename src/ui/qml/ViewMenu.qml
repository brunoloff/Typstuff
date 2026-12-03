import QtQuick
import Typstuff

PMenu {
    id: menu
    signal action(string name)
    property bool sidebarOpen: true
    PMenuItem { text: "Files"; iconName: "files"; onTriggered: menu.action("files") }
    PMenuItem { text: "Outline"; iconName: "listTree"; onTriggered: menu.action("outline") }
    PMenuItem { text: "Search"; iconName: "search"; shortcutText: "Ctrl+Shift+F"; onTriggered: menu.action("search") }
    PMenuItem { text: "History"; iconName: "history"; shortcutText: "Ctrl+Shift+H"; onTriggered: menu.action("history") }
    PMenuItem { text: menu.sidebarOpen ? "Hide side panel" : "Show side panel"; iconName: "menu2"; onTriggered: menu.action("sidebar") }
    PMenuSeparator {}
    // The layout: one choice of three; Ctrl+\ goes on to the next, whichever it is.
    PMenuItem {
        text: "Source and pages side by side"
        radio: true
        checked: !Workspace.settings.oneSide && !Workspace.settings.pagesWindow
        onTriggered: menu.action("layout-split")
    }
    PMenuItem {
        text: "One side at a time"
        radio: true
        checked: Workspace.settings.oneSide && !Workspace.settings.pagesWindow
        onTriggered: menu.action("layout-one")
    }
    PMenuItem {
        text: "Pages in a separate window"
        radio: true
        checked: Workspace.settings.pagesWindow
        onTriggered: menu.action("layout-windows")
    }
    PMenuItem {
        objectName: "nextLayout"
        text: "Next layout"
        shortcutText: "Ctrl+\\"
        onTriggered: menu.action("next-layout")
    }
    PMenuSeparator {}
    // How the pages are laid out: one after another, or one at a time (slides), then with a
    // strip of thumbnails or not: a setting of one page at a time, which can be set from the
    // continuous pages too (the label says so).
    PMenuItem {
        text: "Continuous pages"
        radio: true
        checked: !Workspace.settings.singlePage
        onTriggered: Workspace.settings.singlePage = false
    }
    PMenuItem {
        objectName: "singlePageItem"
        text: "Single page"
        radio: true
        checked: Workspace.settings.singlePage
        onTriggered: Workspace.settings.singlePage = true
    }
    PMenuItem {
        objectName: "pageStripItem"
        text: (Workspace.settings.pageStrip ? "Hide page thumbnails" : "Show page thumbnails")
              + (Workspace.settings.singlePage ? "" : " (single page)")
        iconName: "stack2"
        onTriggered: Workspace.settings.pageStrip = !Workspace.settings.pageStrip
    }
    PMenuSeparator {}
    PMenuItem { text: "Switch sides: type on the pages or in the source"; iconName: "currentLocation"; shortcutText: "Ctrl+Enter"; onTriggered: menu.action("reveal") }
    PMenuItem {
        text: Workspace.settings.authorMargin ? "Hide authors in margin" : "Show authors in margin"
        iconName: "palette"
        onTriggered: menu.action("margin")
    }
    PMenuSeparator {}
    // Zooming acts on the active side: the source's font or the pages.
    PMenuItem { text: "Zoom in"; iconName: "zoomIn"; shortcutText: "Ctrl++"; onTriggered: menu.action("zoom-in") }
    PMenuItem { text: "Zoom out"; iconName: "zoomOut"; shortcutText: "Ctrl+−"; onTriggered: menu.action("zoom-out") }
    PMenuItem { text: "Actual size"; iconName: "zoomReset"; shortcutText: "Ctrl+0"; onTriggered: menu.action("zoom-reset") }
}
