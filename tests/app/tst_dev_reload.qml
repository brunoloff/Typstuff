import QtQuick
import QtTest
import Typstuff

// A development build reloading itself when built again: what the window shows goes to the new
// build (the view asked for), which shows it the same once the project has opened (restored).
AppCase {
    name: "DevReload"

    readonly property string doc: {
        let t = "= Notes\n\n"
        for (let i = 1; i <= 60; ++i)
            t += "Paragraph " + i + " with some words in it.\n\n"
        return t
    }
    function initTestCase() {
        openProject({ "main.typ": doc }, "main.typ")
        tryVerify(() => preview.pageList.count > 1, 10000)
    }

    function test_the_button_waits_for_a_new_build() {
        verify(Workspace.reload.available, "a development build")
        const button = findChild(win, "reloadButton")
        verify(button && !button.visible, "no new build yet: no button")
    }
    function test_the_view_goes_to_the_new_build() {
        toSource()
        editor.select(at("Paragraph 30"), after("Paragraph 30"))
        settle(300)
        Workspace.reload.viewWanted()
        const view = Workspace.reload.view
        compare([view.file, view.anchor, view.cursor], ["main.typ", at("Paragraph 30"), after("Paragraph 30")])
        compare(view.side, "source")
        compare(view.pagesZoom, preview.zoom)
        verify(view.editorScrollY > 0, "scrolled to the selection: " + view.editorScrollY)
        compare(view.panel, win.panel)
        compare(Workspace.lastPlace().position, after("Paragraph 30"), "the project opens there next")
    }
    // The new build: the project open at its place, then the rest as it was.
    QtObject {
        id: fakeReload
        property var view: ({})
        property var restored: ({})
        signal viewWanted()
    }
    Component {
        id: reloaderComponent
        DevReloader {}
    }
    function test_the_new_build_shows_the_view_again() {
        toSource()
        place(at("Paragraph 1 "))
        settle(300)
        fakeReload.restored = { file: "main.typ", anchor: at("Paragraph 40"), cursor: after("Paragraph 40"),
                                side: "page", editorScrollY: 900, pagesScrollY: 700, pagesZoom: 1.5,
                                panel: "outline", sidebarOpen: true }
        const reloader = createTemporaryObject(reloaderComponent, win, { window: win, editor: editor, preview: preview, reload: fakeReload })
        reloader.openedAgain()
        tryCompare(win, "cursorSide", "page", 5000)
        compare([editor.anchorPosition, editor.cursorPosition], [at("Paragraph 40"), after("Paragraph 40")], "the selection")
        compare(win.panel, "outline")
        compare(preview.zoom, 1.5)
        tryVerify(() => Math.abs(preview.pageList.contentY - 700) < 1 && Math.abs(editor.flick.contentY - 900) < 1, 3000,
                  "both sides scrolled as they were: " + preview.pageList.contentY + ", " + editor.flick.contentY)
        preview.zoom = 1
        win.panel = "files"
    }
    // A view from no project (the welcome screen) or with another file restores no selection.
    function test_a_view_of_another_file_keeps_the_cursor() {
        toSource()
        place(at("Paragraph 2 "))
        settle(300)
        fakeReload.restored = { file: "other.typ", anchor: 5, cursor: 9, side: "source", editorScrollY: 0,
                                pagesScrollY: 0, pagesZoom: 1, panel: "files", sidebarOpen: true }
        const reloader = createTemporaryObject(reloaderComponent, win, { window: win, editor: editor, preview: preview, reload: fakeReload })
        reloader.openedAgain()
        settle(800)
        compare(editor.cursorPosition, at("Paragraph 2 "), "not another file's place")
    }
}
