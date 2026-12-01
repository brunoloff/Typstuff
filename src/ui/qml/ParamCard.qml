import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import PeerType
import "ParamHelp.js" as ParamHelp

// In a call's parentheses in the source, on Ctrl+Space: the parameter the cursor is on (how it is
// passed, its default, the values it takes and what it does), and every parameter's name below,
// small, those in the call in green; hovering a name shows that one instead. It follows the
// cursor from call to call; Ctrl+Space again, Esc or leaving every call puts it away.
T.Popup {
    id: card
    required property var area     // the source's text area
    required property var source   // its TypstEditor, for inspecting the cursor's place
    required property bool active  // the source is the side being typed in, nothing else up
    property var focused: null     // ParamHelp.focus for the cursor, or null
    property string previewed: ""  // the name under the mouse
    property bool requested: false // Ctrl+Space asked for it, and the cursor stayed in calls

    readonly property var shownParam: {
        if (!focused)
            return null
        const name = previewed !== "" ? previewed : focused.current
        return focused.params.find(p => p.name === name) || null
    }

    function refresh() {
        const found = area.selectionStart === area.selectionEnd
                      ? ParamHelp.focus(source.inspect(area.cursorPosition), area.cursorPosition) : null
        focused = found
        if (!found)
            requested = false
        if (focused && active && requested)
            open()
        else
            close()
    }
    // Ctrl+Space: shows the card, or puts it away; false outside a call's parentheses.
    function toggle() {
        refreshLater.stop()
        if (opened) {
            dismiss()
            return true
        }
        requested = true
        refresh()
        return requested
    }
    function dismiss() {
        requested = false
        close()
    }
    onActiveChanged: refreshLater.restart()
    onClosed: previewed = ""

    readonly property Timer refreshLater: Timer { interval: 120; onTriggered: card.refresh() }
    readonly property Connections follow: Connections {
        target: card.area
        function onCursorPositionChanged() { card.refreshLater.restart() }
        function onTextChanged() { card.refreshLater.restart() }
    }

    width: 440
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
    padding: 10
    focus: false
    closePolicy: T.Popup.NoAutoClose
    background: Rectangle {
        color: Theme.surface
        radius: Theme.menuRadius
        border.width: 1
        border.color: Theme.borderStrong
    }

    contentItem: ColumnLayout {
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            UiText {
                text: card.shownParam ? card.shownParam.name : (card.focused ? card.focused.call.name : "")
                font.family: Theme.monoFont
                font.weight: Font.Medium
            }
            UiText {
                Layout.fillWidth: true
                text: card.shownParam ? ParamHelp.usage(card.shownParam) : (card.focused && card.focused.call.summary) || ""
                color: Theme.muted
                font.pixelSize: Theme.small
            }
            UiText {
                visible: card.shownParam !== null
                text: card.focused ? card.focused.call.name + " · " + card.focused.params.length
                                     + (card.focused.params.length === 1 ? " parameter" : " parameters") : ""
                color: Theme.faint
                font.pixelSize: Theme.small
            }
        }
        Flow {
            visible: card.shownParam !== null
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: card.shownParam ? card.shownParam.types.concat(card.shownParam.options) : []
                delegate: Rectangle {
                    id: kind
                    required property string modelData
                    required property int index
                    readonly property bool option: index >= card.shownParam.types.length
                    width: kindText.implicitWidth + 12
                    height: 18
                    radius: 4
                    color: option ? Theme.accentBg : Theme.neutral
                    UiText {
                        id: kindText
                        anchors.centerIn: parent
                        text: kind.modelData
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.small - 1
                        color: kind.option ? Theme.accentText : Theme.muted
                    }
                }
            }
        }
        UiText {
            visible: text !== ""
            Layout.fillWidth: true
            text: card.shownParam ? card.shownParam.about : ""
            wrapMode: Text.Wrap
            elide: Text.ElideRight
            maximumLineCount: 5
            font.pixelSize: Theme.small
        }
        Hairline { Layout.fillWidth: true }
        Flow {
            id: cloud
            Layout.fillWidth: true
            spacing: 3
            Repeater {
                model: card.focused ? card.focused.params : []
                delegate: Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool current: card.focused && modelData.name === card.focused.current
                    readonly property bool given: card.focused && card.focused.given.indexOf(modelData.name) >= 0
                    objectName: "param:" + modelData.name
                    width: chipText.implicitWidth + 12
                    height: 19
                    radius: 4
                    color: current ? Theme.accentBg : given ? Theme.successBg : Theme.neutral
                    border.width: hover.hovered ? 1 : 0
                    border.color: Theme.borderStrong
                    UiText {
                        id: chipText
                        anchors.centerIn: parent
                        text: chip.modelData.name
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.small - 1
                        color: chip.current ? Theme.accentText : chip.given ? Theme.successText : Theme.muted
                    }
                    HoverHandler {
                        id: hover
                        onHoveredChanged: card.previewed = hovered ? chip.modelData.name
                                          : card.previewed === chip.modelData.name ? "" : card.previewed
                    }
                }
            }
        }
    }
}
