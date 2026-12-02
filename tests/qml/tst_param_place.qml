import QtQuick
import QtQuick.Controls
import QtTest
import "../../src/ui/qml/ParamPlace.js" as ParamPlace

// The parameter card beside the code when the lines leave room, else under the cursor's line.
Item {
    width: 900; height: 600
    TextArea {
        id: area
        width: 880
        wrapMode: TextEdit.NoWrap
        font.pixelSize: 14
        font.family: "monospace"
    }
    TestCase {
        name: "ParamPlace"
        when: windowShown
        readonly property var card: ({ width: 300, height: 120, narrowest: 300 })

        function test_short_lines_leave_room_beside() {
            area.text = "#text(size: 12pt)[a]\nshort\nshort\nshort\nshort\nshort\nshort\nshort\n"
            area.cursorPosition = 7
            const at = ParamPlace.place(area, card, { x: 40, y: 10 }, { width: 900, height: 600 })
            verify(at.beside, JSON.stringify(at))
            verify(at.x > 40 + area.positionToRectangle(20).x, "right of the line's end: " + at.x)
            verify(Math.abs(at.y - (10 + area.cursorRectangle.y - 4)) < 1, "at the line's height: " + at.y)
        }
        function test_a_long_line_below_puts_it_under() {
            area.text = "#text(size: 12pt)[a]\n" + "x".repeat(110) + "\n"
            area.cursorPosition = 7
            const at = ParamPlace.place(area, card, { x: 40, y: 10 }, { width: 900, height: 600 })
            verify(!at.beside, "the long line would be covered: " + JSON.stringify(at))
            verify(at.y >= 10 + area.cursorRectangle.y + area.cursorRectangle.height, "under the line: " + at.y)
        }
            function test_narrower_beside_down_to_the_narrowest() {
        area.text = "#text(size: 12pt)[a]\nshort\n"
        area.cursorPosition = 7
        const room = { width: 40 + area.positionToRectangle(20).x + 24 + 250 + 8, height: 600 }
        const at = ParamPlace.place(area, { width: 300, height: 120, narrowest: 240 }, { x: 40, y: 10 }, room)
        verify(at.beside, JSON.stringify(at))
        verify(Math.abs(at.width - 250) < 1, "as wide as there is room: " + at.width)
        const under = ParamPlace.place(area, { width: 300, height: 120, narrowest: 280 }, { x: 40, y: 10 }, room)
        verify(!under.beside && under.width === 300, "less room than the narrowest: under, at its width")
    }
        function test_no_room_below_puts_it_above() {
            area.text = "x".repeat(110) + "\n#text(size: 12pt)[a]"
            area.cursorPosition = area.text.length - 3
            const at = ParamPlace.place(area, card, { x: 40, y: 10 }, { width: 900, height: 60 })
            verify(!at.beside)
            compare(at.y, 4, "above, as high as it goes")
        }
    }
}
