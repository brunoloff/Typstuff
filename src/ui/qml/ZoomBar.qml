import QtQuick
import QtQuick.Controls
import PeerType

// Under the pages: back to the cursor, the page shown (in a deck, its slide and step), and the
// zoom (a click on the percentage: Actual size, Fit width, Fit page). Ctrl+PgDown and Ctrl+PgUp,
// on the pages, in the source or the outline, go to the next or the previous slide, past steps
// (SlideMap); Ctrl+G opens the field to type the page (the slide) to go to, in continuous pages
// too.
Row {
    id: bar
    required property var preview // PreviewPane
    required property SlideMap slides
    // In a deck: the shown page's slide and step ({slide, slides, step, steps}), else null.
    readonly property var place: slides.slides.length > 0 ? slides.placeOf(preview.shownPage) : null
    spacing: 4
    Shortcut {
        context: Qt.ApplicationShortcut
        sequence: "Ctrl+PgDown"
        enabled: bar.slides.slides.length > 0
        onActivated: bar.slides.go(1)
    }
    Shortcut {
        context: Qt.ApplicationShortcut
        sequence: "Ctrl+PgUp"
        enabled: bar.slides.slides.length > 0
        onActivated: bar.slides.go(-1)
    }
    Shortcut {
        context: Qt.ApplicationShortcut
        sequence: "Ctrl+G"
        enabled: bar.preview.side === "page" && bar.preview.pageList.count > 0
        onActivated: bar.typePage()
    }
    function typePage() { field.begin() }
    // A page by its index, the cursor on its first text: shown alone (one page at a time, as
    // Ctrl+PgDown goes), else scrolled to the top of the view.
    function goTo(index) {
        if (bar.preview.single) {
            bar.preview.stepPage(index - bar.preview.shownPage, true)
            return
        }
        const page = Math.max(0, Math.min(index, bar.preview.pageList.count - 1))
        bar.slides.showAtTop(page)
        const found = Workspace.carets.positionAt(page, 0, 0)
        if (found.path === bar.preview.editor.path)
            bar.preview.motion.moveTo(found.position, false, page)
    }
    PButton {
        variant: "ghost"
        iconName: "currentLocation"
        implicitWidth: 28
        enabled: bar.preview.myCarets.length > 0 && Workspace.previewing === ""
        onClicked: bar.preview.sideRequested("page")
        Accessible.name: "Type on the pages, at the cursor"
        ToolTip.visible: hovered
        ToolTip.delay: 500
        ToolTip.text: "Type on the pages, at the cursor (Ctrl+Enter switches sides)"
    }
    // One page at a time: which, and back and on.
    Rectangle { visible: bar.preview.single; width: 1; height: 16; color: Theme.border; anchors.verticalCenter: parent.verticalCenter }
    PButton {
        visible: bar.preview.single
        variant: "ghost"; iconName: "chevronUp"; implicitWidth: 28
        enabled: bar.preview.shownPage > 0
        objectName: "previousPage"
        onClicked: bar.slides.look(-1) // looking: in a deck, the cursor keeps to the slide shown
        Accessible.name: "Previous page"
        ToolTip.visible: hovered
        ToolTip.delay: 500
        readonly property string tip: bar.place ? "Previous page (Ctrl+PgUp: previous slide)" : "Previous page"
        ToolTip.text: tip
    }
    // The page shown; a click turns it into a field to type the page (in a deck, the slide) to go to.
    Item {
        id: counterBox
        // Typing a page: shown with continuous pages too (Ctrl+G).
        property bool typing: false
        visible: bar.preview.single || typing
        // As wide as the longest the counter can read for these pages, so that the arrows on
        // either side stay put as it changes (a page with steps, "1 / 9" then "10 / 9").
        width: Math.max(typing ? 88 : 56, widest.width + 12)
        TextMetrics {
            id: widest
            font: counter.font
            readonly property string most: String(bar.preview.pageList.count).replace(/\d/g, "8")
            readonly property int steps: Math.max(1, ...bar.slides.slides.map(s => s.pages.length))
            readonly property string stepsText: String(steps).replace(/\d/g, "8")
            text: Workspace.previewing !== "" ? "Page " + most + " of " + most
                  : !bar.place ? most + " / " + most
                  : "Slide " + most + " of " + most + (steps > 1 ? " · step " + stepsText + " of " + stepsText : "")
        }
        height: 24
        anchors.verticalCenter: parent.verticalCenter
        UiText {
            id: counter
            objectName: "pageCounter"
            anchors.fill: parent
            visible: !field.visible
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            // A past version's pages (History) are not read as slides: then pages, said so.
            text: Workspace.previewing !== "" ? "Page " + (bar.preview.shownPage + 1) + " of " + bar.preview.pageList.count
                  : !bar.place ? (bar.preview.shownPage + 1) + " / " + bar.preview.pageList.count
                  : "Slide " + bar.place.slide + " of " + bar.place.slides
                    + (bar.place.steps > 1 ? " · step " + bar.place.step + " of " + bar.place.steps : "")
            color: Theme.muted
        }
        HoverHandler { id: counterHover; cursorShape: Qt.IBeamCursor }
        TapHandler { onTapped: field.begin() }
        ToolTip.visible: counterHover.hovered && !field.visible
        ToolTip.delay: 500
        ToolTip.text: bar.place ? "Go to a slide: click and type its number (Ctrl+PgDown: the next slide)"
                                : "Go to a page: click and type its number"
        PTextField {
            id: field
            objectName: "pageField"
            anchors.fill: parent
            visible: false
            horizontalAlignment: Text.AlignHCenter
            // What to type, and the numbers there are.
            placeholderText: bar.place ? "Slide 1–" + bar.place.slides : "Page 1–" + bar.preview.pageList.count
            validator: IntValidator { bottom: 1 }
            function begin() {
                text = ""
                counterBox.typing = true
                visible = true
                forceActiveFocus()
            }
            // Enter goes to the page (the slide) typed; Esc does not; either way the keyboard goes back.
            function finish(go) {
                const slide = bar.place && text !== "" ? bar.slides.firstPage(parseInt(text)) : -1
                if (go && text !== "")
                    bar.goTo(slide >= 0 ? slide : parseInt(text) - 1)
                visible = false
                counterBox.typing = false
                bar.preview.keysBack()
            }
            Keys.onReturnPressed: finish(true)
            Keys.onEnterPressed: finish(true)
            Keys.onEscapePressed: finish(false)
            onActiveFocusChanged: if (!activeFocus) { visible = false; counterBox.typing = false }
        }
    }
    PButton {
        visible: bar.preview.single
        variant: "ghost"; iconName: "chevronDown"; implicitWidth: 28
        enabled: bar.preview.shownPage < bar.preview.pageList.count - 1
        objectName: "nextPage"
        onClicked: bar.slides.look(1)
        Accessible.name: "Next page"
        ToolTip.visible: hovered
        ToolTip.delay: 500
        readonly property string tip: bar.place ? "Next page (Ctrl+PgDown: next slide)" : "Next page"
        ToolTip.text: tip
    }
    Rectangle { width: 1; height: 16; color: Theme.border; anchors.verticalCenter: parent.verticalCenter }
    PButton { variant: "ghost"; iconName: "minus"; implicitWidth: 28; onClicked: bar.preview.zoomBy(-1); Accessible.name: "Zoom out" }
    UiText {
        id: percent
        objectName: "zoomPercent"
        width: 48
        horizontalAlignment: Text.AlignHCenter
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(bar.preview.zoom * 100) + "%"
        color: Theme.muted
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: zoomMenu.popup(percent, 0, -zoomMenu.implicitHeight - 4) }
        PMenu {
            id: zoomMenu
            objectName: "zoomMenu"
            PMenuItem { text: "Actual size"; shortcutText: "Ctrl+0"; onTriggered: bar.preview.zoom = 1 }
            PMenuItem { objectName: "fitWidth"; text: "Fit width"; onTriggered: bar.preview.zoomer.fit("width") }
            PMenuItem { objectName: "fitPage"; text: "Fit page"; onTriggered: bar.preview.zoomer.fit("page") }
            onClosed: bar.preview.keysBack()
        }
    }
    PButton { variant: "ghost"; iconName: "plus"; implicitWidth: 28; onClicked: bar.preview.zoomBy(1); Accessible.name: "Zoom in" }
}
