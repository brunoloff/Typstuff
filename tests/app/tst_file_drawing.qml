import QtQuick
import QtTest
import PeerType

// ED-19: a file opened after a long one is drawn whole. A long text is drawn only around the
// view; the next file's text before the place the long one was drawn from stayed blank (its line
// numbers shown, its text not).
AppCase {
    name: "FileDrawing"

    function longText() {
        let t = ""
        for (let i = 1; i <= 400; ++i)
            t += "Line " + i + " of a long text that goes on for a while.\n"
        return t
    }
    function shortText() {
        let t = ""
        for (let i = 1; i <= 150; ++i)
            t += "Short " + i + " WWWWWWWWWWWWWWWWWWWW.\n"
        return t
    }
    function initTestCase() {
        openProject({ "main.typ": longText(), "short.typ": shortText() })
        toSource()
    }

    // How many dark pixels (text) the source shows in its top rows.
    function inkAtTop() {
        const area = editor.textArea
        const image = grabImage(editor)
        const top = area.mapToItem(editor, 0, 0)
        const origin = editor.flick.mapToItem(editor, 0, 0)
        let ink = 0
        for (let y = Math.max(origin.y, 0) + 4; y < origin.y + 120; y += 2)
            for (let x = top.x + 60; x < Math.min(top.x + 400, image.width); x += 2) {
                const c = image.pixel(x, y)
                if (c.r + c.g + c.b < 1.2)
                    ++ink
            }
        return ink
    }

    function test_the_next_file_is_drawn_from_its_top() {
        openFile("main.typ")
        place(at("Line 300 "))
        settle(300) // the long file drawn around line 300 only
        openFile("short.typ")
        tryCompare(editor, "path", "short.typ")
        editor.flick.contentY = 0
        settle(300)
        verify(inkAtTop() > 50, "the top of short.typ shows its text: " + inkAtTop() + " dark pixels")
    }
    // As from the outline: the short file opened at a place in its middle, then scrolled up.
    function test_opened_at_a_place_then_scrolled_up() {
        openFile("main.typ")
        place(at("Line 200 "))
        settle(300)
        win.openFile("short.typ", shortText().indexOf("Short 25"), true)
        tryCompare(editor, "path", "short.typ")
        settle(300)
        editor.flick.contentY = 0
        settle(300)
        verify(inkAtTop() > 50, "the top of short.typ shows its text: " + inkAtTop() + " dark pixels")
    }
}
