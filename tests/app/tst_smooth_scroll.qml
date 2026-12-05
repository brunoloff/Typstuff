import QtQuick
import QtTest
import Typstuff

// ED-34: Settings → Editor → Smooth scrolling: a wheel's notch glides to where it would jump.
AppCase {
    name: "SmoothScroll"

    function lines(n) {
        let t = ""
        for (let i = 1; i <= n; ++i)
            t += "Line " + i + " of the long text.\n"
        return t
    }

    FontMetrics { id: fm; font.family: Theme.monoFont; font.pixelSize: Workspace.settings.editorFontSize }
    function initTestCase() { openProject({ "main.typ": lines(200) }) }
    function init() {
        Workspace.settings.editorFontSize = 14
        Workspace.settings.scrollSpeed = 100
        toSource()
        editor.flick.contentY = 0
    }
    function cleanup() { Workspace.settings.smoothScrolling = false }

    function test_a_notch_glides_to_four_lines() {
        Workspace.settings.smoothScrolling = true
        mouseWheel(area, 50, 50, 0, -120)
        verify(editor.flick.contentY < 4 * fm.height - 1, "not there at once: " + editor.flick.contentY)
        tryVerify(() => Math.abs(editor.flick.contentY - 4 * fm.height) < 1.5, 1000,
                  "glides to four lines: " + editor.flick.contentY)
    }

    // Notches during a glide add up: three quick notches end twelve lines down.
    function test_quick_notches_add_up() {
        Workspace.settings.smoothScrolling = true
        for (let i = 0; i < 3; ++i)
            mouseWheel(area, 50, 50, 0, -120)
        tryVerify(() => Math.abs(editor.flick.contentY - 12 * fm.height) < 1.5, 1000,
                  "twelve lines: " + editor.flick.contentY)
    }

    function test_off_jumps_at_once() {
        mouseWheel(area, 50, 50, 0, -120)
        verify(Math.abs(editor.flick.contentY - 4 * fm.height) < 1.5, "at once: " + editor.flick.contentY)
    }

    // Gliding back up stops at the top.
    function test_a_glide_stays_within_the_text() {
        Workspace.settings.smoothScrolling = true
        mouseWheel(area, 50, 50, 0, 600)
        tryVerify(() => editor.flick.contentY === 0, 1000, "not above the top")
    }
}
