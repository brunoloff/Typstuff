import QtQuick
import QtTest
import Typstuff

// LY-01…LY-08, LY-10, LY-14, LY-24, FM-15, CU-05: the three layouts, and the page side working in
// each.
AppCase {
    name: "Layouts"

    readonly property string doc: "= Layouts\n\nSome words here.\n\nMore words there.\n\nThe last one.\n"

    function initTestCase() { openProject({ "main.typ": doc }) }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        setLayout("split")
        setText(doc, 0)
        place(at("words here"))
        toSource()
    }
    function cleanupTestCase() { setLayout("split") }
    function setLayout(which) {
        win.menuAction("layout-" + which)
        settle(150)
        if (which !== "windows")
            focusMain()
    }
    function layouts() {
        return [{ tag: "side by side", layout: "split" }, { tag: "one side", layout: "one" },
                { tag: "windows", layout: "windows" }]
    }

    // LY-14
    function test_next_layout_cycles() {
        press(Qt.Key_Backslash, Qt.ControlModifier)
        verify(Workspace.settings.oneSide && !Workspace.settings.pagesWindow, "one side at a time")
        verify(win.oneSide)
        press(Qt.Key_Backslash, Qt.ControlModifier)
        verify(!Workspace.settings.oneSide && Workspace.settings.pagesWindow, "separate windows")
        tryVerify(() => win.pagesWindowItem.visible, 2000)
        focusMain()
        press(Qt.Key_Backslash, Qt.ControlModifier)
        verify(!Workspace.settings.oneSide && !Workspace.settings.pagesWindow, "side by side again")
        tryVerify(() => !win.pagesWindowItem.visible, 2000)
    }

    // LY-01: both sides show; LY-02: only the active one.
    // The View menu: Ctrl+\ by "Next layout" only, whatever the layout (by the choice it led to,
    // it seemed to mean something else in each).
    function test_the_menu_shows_next_layout_once() {
        const next = findChild(win, "nextLayout")
        verify(next !== null, "a Next layout item")
        compare(next.shortcutText, "Ctrl+\\")
        const menu = next.parent
        verify(menu.children.length >= 8, "the menu's items: " + menu.children.length)
        let shown = 0
        for (let i = 0; i < menu.children.length; ++i)
            if (menu.children[i].shortcutText === "Ctrl+\\")
                ++shown
        compare(shown, 1, "only there")
    }
    // A choice from a menu with the mouse leaves the keyboard with the text, on either side.
    function test_typing_after_a_menu_choice_data() { return [{ tag: "pages", side: "page" }, { tag: "source", side: "source" }] }
    function test_typing_after_a_menu_choice(data) {
        place(0)
        if (data.side === "page")
            toPage()
        else
            toSource()
        const before = text()
        mouseClick(findChild(win, "menu:View"))
        const item = findChild(win, "singlePageItem")
        tryVerify(() => item.visible, 2000, "the menu open")
        mouseClick(item)
        tryVerify(() => Workspace.settings.singlePage, 2000)
        settle(200)
        try {
            typeRaw("W")
            compare(text().length, before.length + 1, "the key went into the text")
        } finally {
            Workspace.settings.singlePage = false
            setText(before, 0)
        }
    }
    // LY-10: in an open menu, Left and Right open the menu beside it (round from Help to File);
    // Right on a row with a submenu opens that instead; Esc leaves the keys with the text.
    function test_left_and_right_walk_the_menus() {
        const menuOf = name => findChild(win, "menu:" + name).menu
        mouseClick(findChild(win, "menu:View"))
        tryVerify(() => menuOf("View").opened, 2000, "the View menu open")
        keyClick(Qt.Key_Right)
        tryVerify(() => menuOf("Insert").opened && !menuOf("View").visible, 2000, "Right: Insert")
        keyClick(Qt.Key_Left)
        keyClick(Qt.Key_Left)
        tryVerify(() => menuOf("Edit").opened && !menuOf("Insert").visible, 2000, "Left twice: Edit")
        keyClick(Qt.Key_Left)
        keyClick(Qt.Key_Left)
        tryVerify(() => menuOf("Help").opened, 2000, "past File: round to Help")
        keyClick(Qt.Key_Right)
        tryVerify(() => menuOf("File").opened, 2000, "past Help: File")
        // File's third row opens "Open recent": Right there is the submenu's.
        const file = menuOf("File")
        file.currentIndex = 2
        keyClick(Qt.Key_Right)
        settle(200)
        verify(file.visible && !menuOf("Edit").visible, "Right on a submenu's row stays in File")
        keyClick(Qt.Key_Escape)
        keyClick(Qt.Key_Escape)
        tryVerify(() => !file.visible, 2000)
        const before = text()
        typeRaw("W")
        compare(text().length, before.length + 1, "the keys back with the text")
    }
    function test_side_by_side_shows_both() {
        verify(editor.visible && preview.visible)
        verify(preview.width > 200 && editor.width > 200, "both have room")
    }
    function test_one_side_shows_the_active_side() {
        setLayout("one")
        toPage()
        tryVerify(() => preview.parent.opacity === 1, 2000, "the pages cover the editor")
        toSource()
        tryVerify(() => !preview.parent.visible, 2000, "the pages hide on the source side")
    }
    // LY-03
    function test_separate_windows() {
        setLayout("windows")
        tryVerify(() => win.pagesWindowItem.visible, 2000)
        compare(preview.Window.window, win.pagesWindowItem, "the pages are in their own window")
        toPage()
        tryVerify(() => win.pagesWindowItem.active, 3000, "the pages window comes forward")
        press(Qt.Key_Return, Qt.ControlModifier)
        compare(win.cursorSide, "source")
        tryVerify(() => win.active, 3000, "Ctrl+Enter brings the source window forward")
    }
    // LY-04
    function test_closing_the_pages_window_goes_back_to_side_by_side() {
        setLayout("windows")
        tryVerify(() => win.pagesWindowItem.visible, 2000)
        win.pagesWindowItem.close()
        settle(100)
        verify(!Workspace.settings.pagesWindow)
        compare(preview.Window.window, win, "the pages are back beside the source")
    }

    // On the pages in every layout: typing, the arrows and Enter edit and move as on the pages.
    function test_page_side_works_in_every_layout_data() { return layouts() }
    function test_page_side_works_in_every_layout(data) {
        setLayout(data.layout)
        place(after("Some"))
        toPage()
        if (data.layout === "windows")
            tryVerify(() => win.pagesWindowItem.active, 3000)
        type("X")
        verify(text().indexOf("SomeX words") >= 0, "typing edits the source: " + JSON.stringify(text()))
        press(Qt.Key_Down)
        verify(cursor() >= at("More") && cursor() <= after("More words there."), "Down by the pages: " + cursor())
        press(Qt.Key_End)
        verify(cursor() >= after("there.") - 1, "End: " + cursor())
        press(Qt.Key_Return)
        verify(text().indexOf("there.\n\n") >= 0, "Enter: a paragraph")
        press(Qt.Key_Return, Qt.ControlModifier)
        compare(win.cursorSide, "source")
    }
    // FM-15: the formatting shortcuts in each layout, on either side.
    function test_format_shortcut_in_every_layout_data() { return layouts() }
    function test_format_shortcut_in_every_layout(data) {
        setLayout(data.layout)
        editor.select(at("words"), after("words"))
        settle(50)
        toPage()
        if (data.layout === "windows")
            tryVerify(() => win.pagesWindowItem.active, 3000)
        press(Qt.Key_B, Qt.ControlModifier)
        verify(text().indexOf("Some *words* here.") >= 0, JSON.stringify(text()))
    }
    // PD-05 in each layout: completions typed on the pages show in the pages' dock, and work.
    function test_dock_completions_in_every_layout_data() { return layouts() }
    function test_dock_completions_in_every_layout(data) {
        setLayout(data.layout)
        place(after("The last one."))
        toPage()
        if (data.layout === "windows")
            tryVerify(() => win.pagesWindowItem.active, 3000)
        type(" #fig")
        tryCompare(preview.pageDock, "showing", "completions", 3000)
        press(Qt.Key_Return)
        tryVerify(() => text().indexOf("The last one. #figure") >= 0, 3000, JSON.stringify(text()))
        tryVerify(() => preview.pageDock.showing !== "completions", 3000)
    }
    // LY-08 in each layout: zoom acts on the active side.
    function test_zoom_in_every_layout_data() { return layouts() }
    function test_zoom_in_every_layout(data) {
        setLayout(data.layout)
        preview.zoom = 1
        toPage()
        if (data.layout === "windows")
            tryVerify(() => win.pagesWindowItem.active, 3000)
        press(Qt.Key_Plus, Qt.ControlModifier)
        verify(preview.zoom > 1, "the pages zoomed")
        press(Qt.Key_0, Qt.ControlModifier)
        compare(preview.zoom, 1)
    }

    // LY-06, LY-07
    // The marks over the source (here the bracket pair and the find matches) follow the text
    // when its lines wrap anew: a side panel made wider narrows the editor.
    function test_source_marks_follow_a_new_wrap() {
        win.showPanel("files")
        setText("= Layouts\n\n" + "word ".repeat(40) + "(inside) end.\n", 0)
        toSource()
        place(after("(inside)"))
        const match = findChild(editor, "bracketMatch")
        tryVerify(() => match.pair.length === 2, 2000, "the pair marked")
        const boxes = () => match.children.filter(c => c.here !== undefined)
        const where = () => area.positionToRectangle(match.pair[0])
        const width = Workspace.settings.sidePanelWidth
        const before = where()
        Workspace.settings.sidePanelWidth = width + 200
        tryVerify(() => where().y !== before.y || where().x !== before.x, 3000, "the line wrapped anew")
        tryVerify(() => boxes().length === 2 && boxes()[0].x === where().x - 1 && boxes()[0].y === where().y, 2000,
                  "the box on the bracket: " + JSON.stringify(boxes().map(b => [b.x, b.y])) + " " + JSON.stringify(where()))
        Workspace.settings.sidePanelWidth = width
        tryVerify(() => boxes()[0].x === before.x - 1 && boxes()[0].y === before.y, 2000, "and back")
    }
    function test_side_panels() {
        for (const name of ["outline", "search", "history", "files"]) {
            win.railChosen(name)
            compare(win.panel, name)
            verify(win.sidebarOpen)
        }
        win.railChosen("files")
        verify(!win.sidebarOpen, "a click on the open panel's tab hides it")
        win.railChosen("outline")
        verify(win.sidebarOpen && win.panel === "outline", "any tab brings it back")
        win.menuAction("sidebar")
        verify(!win.sidebarOpen, "View → Hide side panel")
        win.menuAction("sidebar")
        verify(win.sidebarOpen)
        win.showPanel("files")
    }
    // History needs both sides: one side at a time does not apply there.
    function test_history_shows_both_sides_in_one_side_layout() {
        setLayout("one")
        win.showPanel("history")
        verify(!win.oneSide)
        win.showPanel("files")
        verify(win.oneSide)
    }

    // LY-05: the layout is kept in the settings (and so on restart).
    function test_layout_is_remembered() {
        setLayout("one")
        verify(Workspace.settings.oneSide)
        const saved = AppTest.readFile(AppTest.dataFolder(), "settings.json")
        verify(JSON.parse(saved).oneSide === true, "saved: " + saved)
    }

    // LY-24: View's page thumbnails item works in both page modes, its label saying what it
    // will do and, in continuous pages, that it is single page's.
    function test_page_thumbnails_item_in_both_modes() {
        const item = findChild(win, "pageStripItem")
        const was = Workspace.settings.pageStrip
        try {
            Workspace.settings.singlePage = false
            Workspace.settings.pageStrip = true
            verify(item.enabled, "not greyed in continuous pages")
            compare(item.text, "Hide page thumbnails (single page)")
            item.triggered()
            verify(!Workspace.settings.pageStrip, "toggled from there too")
            compare(item.text, "Show page thumbnails (single page)")
            Workspace.settings.singlePage = true
            compare(item.text, "Show page thumbnails")
            item.triggered()
            verify(Workspace.settings.pageStrip)
        } finally {
            Workspace.settings.singlePage = false
            Workspace.settings.pageStrip = was
        }
    }
}
