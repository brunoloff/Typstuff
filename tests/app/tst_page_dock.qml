import QtQuick
import QtTest
import PeerType

// PD-01…PD-08: the dock along the bottom of the pages. It shows the path to the cursor (section ›
// calls › …) and the tool for one step: by default the innermost; a step clicked or reached with
// Alt+Shift+Up / Alt+Shift+Down while the cursor stays in it. Double-clicking a step selects its text. The
// dock folds away.
AppCase {
    name: "PageDock"

    readonly property string doc: "= Intro\n\nPlain words here.\n\n"
        + "#figure(table(columns: 2, [T1], [T2]), caption: [Table cap]) <tab>\n\n"
        + "More plain words.\n"
    readonly property var dock: preview ? preview.pageDock : null

    function initTestCase() {
        openProject({ "main.typ": doc }, "main.typ")
        verify(Workspace.errorCount === 0, JSON.stringify(Workspace.diagnostics))
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        setText(doc, 0)
        place(at("Plain words"))
        toPage()
        dock.folded = false
    }
    function labels() { return dock.crumbs.map(c => c.label) }
    function crumb(label) { return findChild(dock, "crumb:" + label) }
    function inTable() {
        place(at("T1", 1))
        tryVerify(() => labels().indexOf("Table") >= 0, 3000, JSON.stringify(labels()))
    }

    function test_1_the_path_to_the_cursor_and_the_innermost_tool() {
        inTable()
        const l = labels()
        compare(l[0], "Intro", "the section first")
        verify(l.indexOf("Figure") >= 0 && l.indexOf("Figure") < l.indexOf("Table"), JSON.stringify(l))
        compare(dock.shownCrumb.label, "Table")
        compare(dock.showing, "card")
        tryCompare(preview.pageCards, "kind", "table", 3000)
        place(at("Plain words", 2))
        tryCompare(dock, "showing", "", 3000)
        compare(labels(), ["Intro"], "plain text: the section only")
    }
    function test_2_a_step_clicked_holds_while_the_cursor_is_in_it() {
        inTable()
        mouseClick(crumb("Figure"))
        tryCompare(dock.shownCrumb, "label", "Figure", 3000)
        tryCompare(preview.pageCards, "kind", "figure", 3000)
        place(at("T2", 1))
        settle(100)
        compare(dock.shownCrumb.label, "Figure", "still inside the figure")
        place(at("More plain"))
        tryVerify(() => dock.chosen === null, 3000, "left it: the choice is gone")
        inTable()
        compare(dock.shownCrumb.label, "Table", "the innermost again")
    }
    function test_3_alt_shift_up_and_down_step_out_and_in() {
        inTable()
        keyClick(Qt.Key_Up, Qt.AltModifier | Qt.ShiftModifier)
        tryCompare(dock.shownCrumb, "label", "Figure", 3000)
        keyClick(Qt.Key_Up, Qt.AltModifier | Qt.ShiftModifier)
        compare(dock.shownCrumb.label, "Figure", "the section has no tool: no further")
        keyClick(Qt.Key_Down, Qt.AltModifier | Qt.ShiftModifier)
        tryCompare(dock.shownCrumb, "label", "Table", 3000)
        compare(text(), doc, "no text moved")
    }
    function test_4_double_click_selects_the_step() {
        inTable()
        const figure = dock.crumbs.find(c => c.label === "Figure")
        mouseDoubleClickSequence(crumb("Figure"))
        tryVerify(() => editor.hasSelection, 3000)
        compare(editor.selectionStart, figure.start)
        compare(editor.selectionEnd, figure.end)
        compare(editor.textRange(figure.start, figure.start + 8), "#figure(")
    }
    // Nothing is outlined on the pages (boxes there got in the way); the dock folds.
    function test_5_nothing_outlined_and_the_dock_folds() {
        inTable()
        tryVerify(() => findChild(dock, "dockTools").height > 0, 3000, "the table's tools")
        verify(findChild(preview, "dockMark") === null, "no box on the pages")
        const tools = findChild(dock, "dockTools")
        verify(tools.height > 0)
        mouseClick(findChild(dock, "dockFold"))
        tryCompare(tools, "height", 0, 3000)
        tryVerify(() => dock.height <= 40, 3000, "only the header: " + dock.height)
        mouseClick(findChild(dock, "dockFold"))
        tryVerify(() => tools.height > 0, 3000)
    }
    // The path, the page arrows and the zoom stay at the bottom as tools open above them.
    function test_6b_the_dock_bar_stays_put() {
        place(at("Plain words", 2))
        settle(600)
        const bar = () => Math.round(findChild(dock, "dockFold").mapToItem(win.contentItem, 0, 0).y)
        const before = bar()
        inTable()
        tryVerify(() => findChild(dock, "dockTools").height > 0, 3000, "a tool shows")
        settle(300)
        compare(bar(), before, "the bar did not move")
        verify(findChild(dock, "dockTools").mapToItem(win.contentItem, 0, 0).y < before, "the tool above it")
    }
    function test_7_the_dock_leaves_the_keyboard_to_the_text() {
        inTable()
        mouseClick(crumb("Figure"))
        mouseClick(findChild(dock, "dockFold"))
        mouseClick(findChild(dock, "dockFold"))
        const before = cursor()
        typeRaw("x")
        tryVerify(() => text().indexOf("[Tx1]") >= 0, 3000, "typed into the cell: " + JSON.stringify(text()))
        compare(cursor(), before + 1)
    }
    // On the first page and on one after it (the room between pages stays the same too).
    function test_8_one_page_at_a_time_the_page_stays_put_data() {
        return [{ tag: "first page", before: "" }, { tag: "second page", before: "#pagebreak()\n\n" }]
    }
    function test_8_one_page_at_a_time_the_page_stays_put(data) {
        setText(doc.replace("Plain words here.\n\n", "Plain words here.\n\n" + data.before), 0)
        Workspace.settings.singlePage = true
        try {
            place(at("T1", 1))
            const page = caretOf(cursor()).page
            place(at("Plain words", 2))
            tryCompare(preview, "shownPage", 0, 3000)
            if (page > 0) {
                place(at("More plain", 2))
                tryCompare(preview, "shownPage", page, 3000)
            }
            settle(200)
            const sheet = () => {
                const item = preview.pageList.itemAtIndex(page)
                const p = item.mapToItem(preview, 0, 0)
                return Math.round(p.y) + "," + Math.round(item.height)
            }
            const plain = sheet()
            inTable()
            tryVerify(() => dock.height > 60, 3000, "the table's tools")
            settle(200)
            compare(sheet(), plain, "the page neither moved nor grew")
        } finally {
            Workspace.settings.singlePage = false
        }
    }
    function test_9_a_selection_shows_the_path_without_a_tool() {
        inTable()
        tryVerify(() => dock.height > 60, 3000)
        editor.select(at("Plain"), after("Plain words"))
        tryVerify(() => dock.height <= 40, 3000, "no tool for a selection: " + dock.height)
    }
    function test_10_my_cursor_stays_in_view_when_the_dock_grows() {
        setText("= Intro\n\n" + "A paragraph of words.\n\n".repeat(25) + "#table(columns: 2, [T1], [T2])\n", 0)
        tryCompare(Workspace, "errorCount", 0, 5000)
        preview.zoom = 2
        try {
            inTable()
            dock.folded = true
            tryVerify(() => dock.height <= 40, 3000)
            // The cursor just above the bottom edge, then the tool comes back over it.
            const list = preview.pageList
            const caret = myCaret()
            const item = list.itemAtIndex(caret.page)
            const bottom = item.y + (caret.top + caret.height) * item.pageScale
            list.contentY = bottom - list.height + 4
            verify(preview.inView(caret, 0), "in view at the bottom")
            dock.folded = false
            tryVerify(() => dock.height > 60, 3000)
            tryVerify(() => preview.inView(myCaret(), 0), 3000, "scrolled above the dock")
        } finally {
            preview.zoom = 1
        }
    }
    function test_11_passing_through_text_the_dock_holds_its_height() {
        inTable()
        tryVerify(() => dock.height > 60 && dock.height === dock.wantedHeight, 3000)
        const tall = dock.height
        place(at("Plain words", 2))
        wait(150)
        compare(dock.height, tall, "still as tall just after leaving the table")
        place(at("T2", 1))
        wait(150)
        compare(dock.height, tall, "and back in: no bounce")
        place(at("Plain words", 2))
        tryVerify(() => dock.height <= 40, 3000, "resting in plain text: only the path")
    }
    function test_6_completions_go_in_the_dock() {
        place(after("More plain words."))
        type(" #fig")
        tryCompare(editor, "completionsOpen", true, 3000)
        tryCompare(dock, "showing", "completions", 3000)
        compare(labels()[labels().length - 1], "Completions")
        verify(editor.completionsDocked)
        keyClick(Qt.Key_Escape)
        tryCompare(editor, "completionsOpen", false, 3000)
    }
    // PD-08: switching to the source keeps the dock's height, so that the pages do not resize;
    // back on the pages in plain text, it goes back to the bar once the cursor rests.
    function test_12_switching_sides_keeps_the_dock() {
        inTable()
        tryVerify(() => dock.height > 60 && dock.height === dock.wantedHeight, 3000)
        const tall = dock.height
        const pagesHeight = preview.pageList.height
        toSource()
        settle(600)
        compare(dock.height, tall, "the source active: as tall")
        compare(preview.pageList.height, pagesHeight, "the pages not resized")
        place(at("Plain words", 2))
        toPage()
        tryVerify(() => dock.height <= 40, 3000, "back on the pages in plain text: the bar only")
    }
}
