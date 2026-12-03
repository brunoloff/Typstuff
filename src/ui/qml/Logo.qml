import QtQuick
import Typstuff

// The typstuff wordmark (deploy/logo, made by packages/typstuff), its letters inkHeight high:
// the item is the ink's box, the picture's transparent margin left outside it. The light
// letters on a dark background.
Item {
    id: logo
    property real inkHeight: 32
    // The item's size for one of the picture's pixels (838 × 269, the ink 738 × 190 from 57, 50).
    readonly property real ratio: inkHeight / 190
    implicitWidth: 738 * ratio
    implicitHeight: inkHeight
    Accessible.role: Accessible.Graphic
    Accessible.name: "typstuff"
    Image {
        x: -57 * logo.ratio
        y: -50 * logo.ratio
        width: 838 * logo.ratio
        height: 269 * logo.ratio
        source: Theme.background.hslLightness < 0.5 ? "qrc:/logo/typstuff-dark.png"
                                                     : "qrc:/logo/typstuff.png"
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
    }
}
