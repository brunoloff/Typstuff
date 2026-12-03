import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import PeerType

// The document's headings, figures and labels, who is in which section, and where the errors
// are; filtered by what is typed at the top (Enter searches the project for it). A deck's slides are rearranged here: dragged to
// another place, or with a right click's Move up, Move down, Duplicate and Delete (OutlineSlides);
// so are an article's sections, among their siblings (OutlineSections).
Item {
    id: panel
    required property var editor // EditorPane
    signal placeChosen(string path, int position)
    property string query: ""
    readonly property alias slideMenu: slideMenu // for the app's tests
    readonly property alias sectionMenu: sectionMenu
    OutlineSlides {
        id: slideMenu
        editor: panel.editor
        onPlaceChosen: (path, position) => panel.placeChosen(path, position)
    }
    OutlineSections {
        id: sectionMenu
        editor: panel.editor
        onPlaceChosen: (path, position) => panel.placeChosen(path, position)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            UiText { text: "Outline"; font.weight: Font.Medium; Layout.fillWidth: true }
            PButton {
                variant: "ghost"; iconName: "adjustmentsHorizontal"; implicitWidth: 24; implicitHeight: 24
                checked: showLabels
                onClicked: showLabels = !showLabels
                Accessible.name: "Show labels"
                ToolTip.visible: hovered
                ToolTip.delay: 500
                ToolTip.text: showLabels ? "Hide the labels (<name>)" : "Show the labels (<name>) too"
                property bool showLabels: false
                id: labelsToggle
            }
        }
        PTextField {
            objectName: "outlineFilter"
            Layout.fillWidth: true
            implicitHeight: 28
            placeholderText: "Filter the outline"
            onTextChanged: panel.query = text.trim().toLowerCase()
            onAccepted: window.searchFor(text)
        }
        ListView {
            id: rows
            objectName: "outlineRows"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 1
            model: Workspace.outline.filter(e => (e.kind !== "label" || labelsToggle.showLabels)
                                                 && (panel.query === "" || e.text.toLowerCase().indexOf(panel.query) >= 0))
            // The heading the cursor is under, in the file being edited.
            readonly property int hereIndex: {
                let found = -1
                for (let i = 0; i < model.length; ++i)
                    if (model[i].kind === "heading" && model[i].path === window.currentFile && model[i].position <= window.cursorPosition)
                        found = i
                return found
            }
            // A slide's or a section's row dragged: the row it would go before (count: past the last), or -1.
            property int dropAt: -1
            function rowAt(y) {
                const i = indexAt(width / 2, y + contentY)
                return i >= 0 ? i : y + contentY < 0 ? 0 : count
            }
            Rectangle { // where the dragged slide or section would go
                visible: rows.dropAt >= 0
                width: rows.width
                height: 2
                color: Theme.accent
                y: (rows.dropAt < rows.count ? rows.dropAt * 27 : rows.contentHeight) - 1 // in the list's content
                z: 2
            }
            delegate: Rectangle {
                id: row
                required property var modelData
                width: ListView.view.width
                height: 26
                radius: 5
                required property int index
                readonly property bool here: index === ListView.view.hereIndex
                // The row a right click's menu acts on is the one marked while it is open.
                readonly property bool marked: slideMenu.visible ? slideMenu.isFor(row.modelData)
                                             : sectionMenu.visible ? sectionMenu.isFor(row.modelData) : row.here
                color: marked ? Theme.accentBg : hover.hovered ? Theme.hover : "transparent"
                opacity: drag.active ? 0.5 : 1
                Row {
                    x: 4 + (row.modelData.kind === "heading" ? (row.modelData.level - 1) * 12 : 12)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Icon {
                        visible: row.modelData.kind !== "heading"
                        name: row.modelData.kind === "figure" ? "photo" : "tag"
                        size: 14
                        color: Theme.muted
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    UiText {
                        id: title
                        text: row.modelData.text
                        // Cut in the middle: slides of one title keep their "(2/3)".
                        elide: Text.ElideMiddle
                        color: row.marked ? Theme.accentText
                             : row.modelData.kind === "heading" && row.modelData.level === 1 ? Theme.ink : Theme.muted
                        width: Math.min(implicitWidth, row.width - parent.x - trailing.width - 16)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    // Slides of one title: the first words of each, to tell them apart.
                    UiText {
                        visible: (row.modelData.detail ?? "") !== ""
                        text: row.modelData.detail ?? ""
                        color: Theme.faint
                        elide: Text.ElideRight
                        width: Math.max(0, row.width - parent.x - title.width - trailing.width - 22)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                Row {
                    id: trailing
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Repeater {
                        model: row.modelData.people
                        delegate: Rectangle { required property int modelData; width: 7; height: 7; radius: 3.5; color: Theme.personColor(modelData); anchors.verticalCenter: parent.verticalCenter }
                    }
                    Row {
                        visible: row.modelData.errors > 0
                        spacing: 3
                        Icon { name: "alertCircle"; size: 13; color: Theme.dangerText }
                        UiText { text: row.modelData.errors; font.pixelSize: Theme.small; color: Theme.dangerText }
                    }
                }
                // A hover a menu closing left on the row shows no tip (Tips).
                property bool quiet: false
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: row.quiet = hovered && Tips.fromClosing() }
                // The whole title when it is cut short: under the row from its title's start
                // (centred over the row, a long one ran off the window's left edge).
                ToolTip {
                    objectName: "outlineTip"
                    visible: hover.hovered && title.truncated && !row.quiet
                    delay: 500
                    x: 12
                    y: row.height + 2
                    text: row.modelData.text + ((row.modelData.detail ?? "") !== "" ? " — " + row.modelData.detail : "")
                }
                TapHandler { onTapped: panel.placeChosen(row.modelData.path, row.modelData.position) }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: point => slideMenu.isSlide(row.modelData)
                                       ? slideMenu.openFor(row.modelData, row, point.position.x, point.position.y)
                                       : sectionMenu.openFor(row.modelData, row, point.position.x, point.position.y)
                }
                DragHandler {
                    id: drag
                    target: null
                    xAxis.enabled: false
                    readonly property bool slide: slideMenu.isSlide(row.modelData)
                    enabled: slide || sectionMenu.isSection(row.modelData) && row.modelData.path === panel.editor.path
                    onCentroidChanged: if (active) rows.dropAt = rows.rowAt(row.mapToItem(rows, centroid.position).y)
                    onActiveChanged: {
                        if (active || rows.dropAt < 0)
                            return
                        const at = rows.dropAt
                        rows.dropAt = -1
                        if (slide)
                            slideMenu.drop(rows.model, row.index, at)
                        else
                            sectionMenu.drop(rows.model, row.index, at)
                    }
                }
            }
        }
        UiText {
            visible: Workspace.outline.length === 0
            text: "Headings appear here as you write them (= Heading)."
            color: Theme.faint
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
    }
}
