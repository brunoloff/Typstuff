import QtQuick
import QtTest
import Typstuff

// NV-01…NV-09, NV-19, CP-13, LY-11: the outline (filtered), search, the command palette, the
// problems list and the list of keyboard shortcuts.
AppCase {
    name: "Navigation"

    readonly property string mainText: "= Intro <intro>\n\nAlpha tensor words.\n\n"
        + "#heading(level: 2)[Called heading]\n\nSee #link(<intro>)[it].\n\n"
        + "#figure([Boxed], caption: [Fig]) <fig>\n\n#include \"part.typ\"\n\n== Last\n\nThe tensor end.\n"
    readonly property string partText: "= Part heading\n\nA tensor in the part.\n"

    function initTestCase() { openProject({ "main.typ": mainText, "part.typ": partText }) }
    function init() {
        if (editor.path !== "main.typ")
            openFile("main.typ")
        setText(mainText, 0)
        toSource()
        tryVerify(() => Workspace.outline.length > 0, 3000)
    }

    // NV-01
    function test_outline_entries() {
        const o = Workspace.outline
        const headings = o.filter(e => e.kind === "heading").map(e => e.text)
        verify(headings.indexOf("Intro") >= 0 && headings.indexOf("Called heading") >= 0
               && headings.indexOf("Last") >= 0 && headings.indexOf("Part heading") >= 0, JSON.stringify(headings))
        compare(o.find(e => e.text === "Called heading").level, 2)
        verify(o.some(e => e.kind === "figure"), "figures listed")
        const labels = o.filter(e => e.kind === "label")
        compare(labels.filter(e => e.text === "intro").length, 1, "a label where defined, not in #link(<intro>)")
        verify(labels.some(e => e.text === "fig"))
        compare(o[0].path, "main.typ", "the main file first")
    }
    // NV-02: a jump moves both sides.
    function test_outline_jump() {
        const entry = Workspace.outline.find(e => e.text === "Last")
        win.showPanel("outline")
        win.openFile(entry.path, entry.position)
        settle(200)
        cursorIs(entry.position, "the editor goes there")
        tryVerify(() => preview.inView(caretOf(entry.position), 0), 2000, "the pages show it")
        win.showPanel("files")
    }
    function test_outline_jump_to_another_file() {
        const entry = Workspace.outline.find(e => e.text === "Part heading")
        win.openFile(entry.path, entry.position)
        tryCompare(editor, "path", "part.typ")
        settle(200)
        cursorIs(entry.position, "in the part")
    }
    // NV-05, NV-06
    function test_search() {
        const hits = Workspace.search("tensor", "main.typ")
        compare(hits.length, 3)
        compare(hits[0].path, "main.typ", "the current file's matches first")
        compare(hits[2].path, "part.typ")
        compare(Workspace.search("TENSOR", "main.typ").length, 3, "case aside")
        compare(Workspace.search("nothing like it", "main.typ").length, 0)
    }
    function test_ctrl_shift_f_takes_the_selection() {
        editor.select(at("tensor"), after("tensor"))
        settle(50)
        press(Qt.Key_F, Qt.ControlModifier | Qt.ShiftModifier)
        compare(win.panel, "search")
        const panel = win.sidePanelItem.searchPanelItem
        tryVerify(() => panel.hits.length === 3, 2000, "the selection is the query")
        const before = text()
        keyClick(Qt.Key_Return)
        settle(200)
        compare(editor.selectionStart, panel.hits[0].position, "Enter goes to the first")
        compare(editor.selectedText, "tensor", "the match selected")
        keyClick(Qt.Key_Return)
        settle(200)
        compare(editor.selectionStart, panel.hits[1].position, "Enter again: the next one")
        keyClick(Qt.Key_Return, Qt.ShiftModifier)
        settle(200)
        compare(editor.selectionStart, panel.hits[0].position, "Shift+Enter: back")
        compare(text(), before, "the keys never reached the text")
        // An edit: the matches as the text is now.
        editor.replaceRange(at("tensor words"), after("tensor"), "matrix")
        tryVerify(() => panel.hits.length === 2, 3000, "updated: " + panel.hits.length)
        editor.replaceRange(at("matrix words"), after("matrix"), "tensor")
        win.showPanel("files")
    }
    function test_search_escape_goes_back() {
        press(Qt.Key_F, Qt.ControlModifier | Qt.ShiftModifier)
        settle(100)
        keyClick(Qt.Key_Escape)
        settle(100)
        verify(editor.editorFocused, "back to the editor")
        win.showPanel("files")
    }
    // NV-07
    function test_palette() {
        press(Qt.Key_K, Qt.ControlModifier)
        const palette = win.paletteItem
        tryVerify(() => palette.visible, 2000)
        typeRaw("Last")
        palette.refresh()
        verify(palette.results.some(r => r.group === "Headings" && r.text === "Last"), JSON.stringify(palette.results))
        const item = palette.results.find(r => r.text === "Last")
        palette.choose(item)
        settle(200)
        verify(!palette.visible)
        cursorIs(item.position, "chosen heading")
    }
    // Text that names no command, heading or file: the palette offers to search for it.
    function test_palette_searches_for_other_text() {
        press(Qt.Key_K, Qt.ControlModifier)
        const palette = win.paletteItem
        tryVerify(() => palette.visible, 2000)
        typeRaw("tensor words")
        palette.refresh()
        compare(palette.results.length, 1, JSON.stringify(palette.results))
        compare(palette.results[0].search, "tensor words")
        keyClick(Qt.Key_Return)
        tryCompare(win, "panel", "search", 2000)
        tryVerify(() => win.sidePanelItem.searchPanelItem.hits.length > 0, 3000, "searched")
        focusMain()
    }
    function test_palette_files_and_commands() {
        press(Qt.Key_K, Qt.ControlModifier)
        const palette = win.paletteItem
        tryVerify(() => palette.visible, 2000)
        typeRaw("part")
        palette.refresh()
        verify(palette.results.some(r => r.group === "Files" && r.text === "part.typ"))
        palette.close()
        press(Qt.Key_K, Qt.ControlModifier)
        typeRaw("next layout")
        palette.refresh()
        const cmd = palette.results.find(r => r.action === "next-layout")
        verify(cmd !== undefined)
        palette.choose(cmd)
        settle(100)
        verify(Workspace.settings.oneSide, "the command ran")
        win.menuAction("layout-split")
        focusMain()
    }
    // NV-08, NV-04
    function test_problems() {
        place(after("Alpha tensor words."))
        type(" #oops")
        tryVerify(() => Workspace.errorCount > 0, 3000)
        const d = Workspace.diagnostics.find(x => x.error)
        compare(d.path, "main.typ")
        verify(d.message.length > 0)
        editor.showProblems()
        tryVerify(() => editor.problemsPopup.visible, 2000)
        editor.problemsPopup.chosen(d.path, d.start)
        editor.problemsPopup.close()
        settle(100)
        cursorIs(d.start, "a problem jumps")
        tryVerify(() => Workspace.outline.find(e => e.text === "Intro").errors === 1, 3000,
                  "the outline marks the section: " + JSON.stringify(Workspace.outline[0]))
        compare(Workspace.outline.find(e => e.text === "Last").errors, 0, "not the others")
    }
    // The list open while the last error is fixed: it goes, not left empty.
    function test_problems_close_when_fixed() {
        place(after("Alpha tensor words."))
        type(" #oops")
        tryVerify(() => Workspace.errorCount > 0, 3000)
        editor.showProblems()
        tryVerify(() => editor.problemsPopup.visible, 2000)
        editor.replaceRange(at(" #oops"), after(" #oops"), "")
        tryCompare(Workspace, "errorCount", 0, 5000)
        tryVerify(() => !editor.problemsPopup.visible, 2000, "an empty list stays open")
    }

    // LY-11: Help → Keyboard shortcuts lists the keys, grouped: the menus' (the mouse's too),
    // the palette's, the toolbar's; not the palette itself.
    function test_keyboard_shortcuts_are_listed() {
        const item = findChild(win, "shortcutsItem")
        item.triggered()
        const dialog = findChild(win, "shortcutsDialog")
        tryVerify(() => dialog.opened, 2000, "the list opens")
        verify(!win.paletteItem.visible, "not the palette")
        const has = (group, text, keys) => dialog.rows.some(r => r.group === group && r.text === text && r.keys === keys)
        verify(has("Edit", "Undo", "Ctrl+Z"), JSON.stringify(dialog.rows.slice(0, 8)))
        verify(has("Mouse on the pages", "Select a word", "Double-click"))
        verify(has("Formatting", "Bold", "Ctrl+B"))
        verify(dialog.rows.some(r => r.group === "Commands" && r.keys === "Alt+Shift+Up"), "the palette's own")
        verify(!dialog.rows.some(r => r.group === "Commands" && r.keys === "Ctrl+Z"), "each key once")
        dialog.close()
    }
    // LY-11: every key the list gives is a key the app has: a Shortcut's (read from the window),
    // or one of those the text itself takes (its key handlers, listed here); Ctrl+K is the
    // palette, Ctrl+G goes to a line or page (round 25: "Go to… Ctrl+K").
    readonly property var keysOfTheText: ["Ctrl+Z", "Ctrl+Shift+Z", "Ctrl+X", "Ctrl+C", "Ctrl+V", "Alt+Up", "Alt+Down",
        "Ctrl+Space", "Tab", "F12", "Ctrl+Up", "Ctrl+Down", "Ctrl+/"]
    function test_the_listed_keys_are_the_apps() {
        findChild(win, "shortcutsItem").triggered()
        const dialog = findChild(win, "shortcutsDialog")
        tryVerify(() => dialog.opened, 2000)
        const real = new Set(AppTest.shortcutKeys(win).concat(keysOfTheText.map(k => AppTest.keySequence(k))))
        verify(real.has("Ctrl+G") && real.has("F6") && real.has("Ctrl+PgDown"), "the window's shortcuts read: " + [...real])
        const unknown = []
        for (const r of dialog.rows.filter(r => r.group !== "Mouse on the pages"))
            for (const k of r.keys.split(/, | or /).filter(k => !/click|drag/i.test(k)))
                if (!real.has(AppTest.keySequence(k.replace("−", "-"))))
                    unknown.push(r.text + ": " + k)
        compare(unknown, [], "listed but bound nowhere")
        const row = keys => dialog.rows.filter(r => r.keys === keys).map(r => r.text)
        verify(row("Ctrl+K").every(t => /palette/i.test(t)), "Ctrl+K is the palette: " + row("Ctrl+K"))
        verify(row("Ctrl+G").some(t => /line/.test(t)), "Ctrl+G listed")
        for (const keys of ["Ctrl+PgDown, Ctrl+PgUp", "Tab", "F6, Shift+F6", "F8, Shift+F8"])
            verify(row(keys).length === 1, keys + " listed")
        verify(row("Alt+Up").some(t => /line, item or section/.test(t)), "Alt+Up moves a line, an item or a section: " + row("Alt+Up"))
        verify(row("Ctrl+Alt+Up").some(t => /slide up/.test(t)) && row("Ctrl+Alt+Down").length === 1,
               "Ctrl+Alt+Up and Down move the slide: " + row("Ctrl+Alt+Up"))
        verify(row("F7").some(t => /misspelt/.test(t)) && row("Shift+F7").length === 1, "F7 and Shift+F7 listed: " + row("F7"))
        dialog.close()
    }
    // Edit → Go to line opens the source's line box (on the pages, the page field).
    function test_edit_go_to_opens_the_line_box() {
        toSource()
        findChild(win, "goToItem").triggered()
        const box = findChild(win, "goToLine")
        tryVerify(() => box.opened, 2000, "the line box")
        keyClick(Qt.Key_Escape)
        tryVerify(() => !box.opened, 2000)
    }
    // NV-19: the outline's field filters it as typed (its placeholder says so).
    function test_the_outline_is_filtered() {
        win.showPanel("outline")
        const panel = win.sidePanelItem.outlinePanel
        const field = findChild(panel, "outlineFilter")
        compare(field.placeholderText, "Filter the outline")
        const rows = findChild(panel, "outlineRows")
        const all = rows.count
        field.text = "part"
        tryVerify(() => rows.count === 1, 2000, "one row: " + rows.count + " of " + all)
        field.text = ""
        tryCompare(rows, "count", all)
        win.showPanel("files")
    }
}
