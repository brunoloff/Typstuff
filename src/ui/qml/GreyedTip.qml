import QtQuick
import QtQuick.Controls
import PeerType

// Why a toolbar button is greyed, on hover: a disabled button takes no hover itself, so the bar
// watches the mouse (its own HoverHandler: one on an item over the buttons would keep the hover
// from them) and this names the reason over the button under it ("Bold: not available inside
// math").
Item {
    id: tip
    required property Item host  // the toolbar, an ancestor of the buttons
    required property HoverHandler hover // the toolbar's
    required property Item row   // the buttons
    property string reason: ""   // why the greyed buttons are greyed here
    property Item over: null     // the greyed button under the mouse
    readonly property alias tipItem: tool // for the app's tests

    function look() {
        if (!hover.hovered || reason === "" || !host.enabled) {
            over = null
            return
        }
        const p = host.mapToItem(row, hover.point.position.x, hover.point.position.y)
        const child = row.childAt(p.x, p.y)
        over = child && !child.enabled ? child : null
    }
    onReasonChanged: look()
    Connections {
        target: tip.hover
        function onPointChanged() { tip.look() }
        function onHoveredChanged() { tip.look() }
    }
    ToolTip {
        id: tool
        parent: tip.over ?? tip
        visible: tip.over !== null
        delay: 400
        // The button's own tip, without its keys, then why.
        text: tip.over && tip.over.tip ? tip.over.tip.replace(/ \(.*$/, "") + ": " + tip.reason // qmllint disable missing-property
                                       : tip.reason.charAt(0).toUpperCase() + tip.reason.slice(1)
    }
}
