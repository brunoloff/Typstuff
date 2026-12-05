import QtQuick
import QtQuick.Controls
import Typstuff
import "NavHelp.js" as NavHelp
import "TextPlaces.js" as TextPlaces

// Getting around the source, laid over its text: with Ctrl held, what has a definition is
// underlined (and says where it is), and a click there or F12 goes to it; on a label or a
// reference to one, a strip lists every reference to it, F8 and Shift+F8 stepping through;
// where a jump lands, the line flashes.
Item {
    id: nav
    required property var area     // the source's text area (this item fills it)
    required property var source   // its TypstEditor
    required property bool active  // the source is the side being typed in
    property bool completionsOpen: false
    signal definitionChosen(var definition)
    signal referenceChosen(string path, int position)
    signal notFound(string what)

    property var link: null        // {start, end, definition} under the mouse with Ctrl held
    property point mouse: Qt.point(-1, -1)
    property bool ctrl: false      // held, as the editor's keys tell (a hover carries no keys)
    property int asking: -1
    property string purpose: ""    // "hover" or "go"
    readonly property alias references: strip

    function ask(position, why) {
        asking = position
        purpose = why
        Workspace.findDefinition(source.path, position)
    }
    // The mouse moved (point), or Ctrl was pressed or let go (held true or false).
    function hover(point, held) {
        if (point)
            mouse = point
        if (held !== undefined)
            ctrl = held
        if (!ctrl || mouse.x < 0) {
            link = null
            hoverAsk.stop()
            return
        }
        const position = area.positionAt(mouse.x, mouse.y)
        const token = NavHelp.tokenAt(area.text, position, source.language.id)
        if (!token || token.kind === "label") {
            link = null
            return
        }
        if (link && position >= link.start && position <= link.end)
            return
        hoverAsk.position = position
        hoverAsk.restart()
    }
    // A Ctrl+click: true when it was on a link (and went there).
    function clicked(x, y) {
        const position = area.positionAt(x, y)
        if (!link || position < link.start || position > link.end)
            return false
        const definition = link.definition
        link = null
        definitionChosen(definition)
        return true
    }
    function goFromCursor() { ask(area.cursorPosition, "go") }
    function flash(position) {
        const r = area.positionToRectangle(Math.min(position, area.length))
        flashBar.y = r.y
        flashBar.height = r.height
        flashing.restart()
    }

    Timer { id: hoverAsk; property int position: -1; interval: 120; onTriggered: nav.ask(position, "hover") }
    Connections {
        target: Workspace
        function onDefinitionFound(path, position, definition) {
            if (path !== nav.source.path || position !== nav.asking)
                return
            nav.asking = -1
            if (nav.purpose === "go") {
                if (definition.kind)
                    nav.definitionChosen(definition)
                else
                    nav.notFound("Nothing is defined here")
                return
            }
            const token = NavHelp.tokenAt(nav.area.text, position, nav.source.language.id)
            nav.link = definition.kind && token ? { start: token.start, end: token.end, definition: definition } : null
        }
    }

    HoverHandler {
        id: pointer
        cursorShape: nav.link ? Qt.PointingHandCursor : Qt.IBeamCursor
        onPointChanged: nav.hover(point.position)
        onHoveredChanged: if (!hovered) nav.hover(Qt.point(-1, -1))
    }

    // The link's underline, and where it goes.
    Rectangle {
        id: underline
        visible: nav.link !== null
        readonly property rect from: nav.link ? TextPlaces.rectOf(nav.area, nav.link.start) : Qt.rect(0, 0, 0, 0)
        readonly property rect to: nav.link ? TextPlaces.rectOf(nav.area, nav.link.end) : Qt.rect(0, 0, 0, 0)
        x: from.x
        y: from.y + from.height - 2
        width: to.y === from.y ? Math.max(4, to.x - from.x) : 40
        height: 1.5
        color: Theme.accent
        ToolTip.visible: visible
        ToolTip.delay: 300
        ToolTip.text: !nav.link ? ""
            : nav.link.definition.kind === "place" ? "Defined in " + nav.link.definition.path + ", line "
                                                      + nav.link.definition.line + " · Ctrl+click or F12"
            : nav.link.definition.kind === "file" ? "Opens " + nav.link.definition.path + " · Ctrl+click or F12"
            : nav.link.definition.name + " is one of Typst's own functions"
    }

    // Where a jump landed: its line, for a moment.
    Rectangle {
        id: flashBar
        x: -nav.area.leftPadding
        width: nav.area.width
        color: Theme.warningBg
        opacity: 0
        z: -1
        SequentialAnimation on opacity {
            id: flashing
            running: false
            NumberAnimation { to: 1; duration: 80 }
            PauseAnimation { duration: 500 }
            NumberAnimation { to: 0; duration: 700 }
        }
    }

    ReferenceStrip {
        id: strip
        area: nav.area
        source: nav.source
        active: nav.active
        completionsOpen: nav.completionsOpen
        onChosen: (path, position) => nav.referenceChosen(path, position)
    }
}
