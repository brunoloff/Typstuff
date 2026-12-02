import QtQuick
import QtTest
import PeerType

// ED-19: the source is drawn to the foot of its view, and a file opened after a long one is drawn
// whole. A bottom padding of the text area left the last lines of the view blank (their numbers
// shown, their text not): Qt clips a scrolled text area's text to the view less its paddings.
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

    // A file opened for the first time shows its top, with the cursor there (not the end, where
    // loading its text leaves the cursor).
    function test_a_file_seen_first_opens_at_its_top() {
        place(at("Line 300 "))
        settle(300)
        openFile("short.typ")
        tryCompare(editor, "path", "short.typ")
        settle(300)
        compare(cursor(), 0)
        compare(editor.flick.contentY, 0)
    }
    // How many dark pixels the source shows in the band of rows [top, bottom) of its view, as
    // the window draws it (the text item alone would be drawn without the clip it gets there).
    function inkIn(top, bottom) {
        const image = grabImage(win.contentItem)
        const origin = editor.flick.mapToItem(win.contentItem, 0, 0)
        const left = editor.textArea.mapToItem(win.contentItem, 0, 0).x
        let ink = 0
        for (let y = origin.y + top; y < origin.y + bottom; y += 1)
            for (let x = left + 60; x < left + 400; x += 2) {
                const c = image.pixel(x, y)
                if (c.r + c.g + c.b < 1.2)
                    ++ink
            }
        return ink
    }
    // Scrolled up by the wheel from the end, the lines at the foot of the view are drawn too.
    function test_the_bottom_line_is_drawn_after_scrolling() {
        openFile("short.typ")
        tryCompare(editor, "path", "short.typ")
        place(text().length)
        settle(300)
        const list = editor.flick
        for (const notches of [3, -1]) {
            mouseWheel(list, list.width / 2, list.height / 2, 0, 120 * notches)
            settle(300)
        }
        const h = list.height
        verify(inkIn(h - 34, h - 4) > 20, "the last rows show text: " + inkIn(h - 34, h - 4))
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
