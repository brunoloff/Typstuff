pragma ComponentBehavior: Bound
import QtQuick
import PeerType

// The find bar's matches marked on one page, as they are in the source (the current one
// stronger), and the source's misspelt words with a wavy line. Below the page's cutPx, everything moves down by its gap (the space opened for the
// source lens).
Item {
    id: marks
    objectName: "pageFindMarks"
    required property var pageItem // the preview's page: {index, pageScale, cutPx, gap}
    property var areas: [] // the find bar's pageAreas, for every page
    property var spellAreas: [] // the misspelt words' (SourceSpelling's pageAreas)
    readonly property int pageIndex: pageItem.index
    readonly property real pageScale: pageItem.pageScale
    readonly property real cutPx: pageItem.cutPx
    readonly property real gap: pageItem.gap
    function shifted(y) { return gap > 0 && y >= cutPx ? y + gap : y }

    Repeater {
        model: marks.areas.filter(a => a.page === marks.pageIndex)
        delegate: Rectangle {
            required property var modelData
            x: modelData.x * marks.pageScale
            y: marks.shifted(modelData.y * marks.pageScale)
            width: modelData.width * marks.pageScale
            height: modelData.height * marks.pageScale
            radius: 1
            color: Qt.alpha(Theme.warningBorder, modelData.current ? 0.5 : 0.25)
            border.width: modelData.current ? 1 : 0
            border.color: Theme.warningText
        }
    }
    Repeater {
        model: marks.spellAreas.filter(a => a.page === marks.pageIndex)
        delegate: Wave {
            required property var modelData
            objectName: "pageSpellingWave"
            color: Qt.alpha(Theme.dangerText, 0.7)
            x: modelData.x * marks.pageScale
            y: marks.shifted((modelData.y + modelData.height) * marks.pageScale) - 2
            width: Math.max(4, modelData.width * marks.pageScale)
        }
    }
}
