pragma ComponentBehavior: Bound
import QtQuick
import PeerType

// The markers on one page: of the calls that draw nothing (SpacerMarker, the one the cursor is
// in darker) and of where a slide's steps start (StepMark).
Item {
    id: marks
    required property int pageIndex
    required property real pageScale
    property var spacers: [] // SpacerMarkers' places
    property var steps: []   // SlideMap's step places
    property int current: -1 // the start of the call the cursor is in

    Repeater {
        model: marks.spacers.filter(p => p.page === marks.pageIndex)
        delegate: SpacerMarker {
            required property var modelData
            place: modelData
            pageScale: marks.pageScale
            current: marks.current === modelData.start
        }
    }
    Repeater {
        model: marks.steps.filter(p => p.page === marks.pageIndex)
        delegate: StepMark {
            required property var modelData
            place: modelData
            pageScale: marks.pageScale
        }
    }
}
