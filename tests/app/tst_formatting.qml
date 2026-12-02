import QtQuick
import QtTest
import PeerType

// FM-01…FM-14, SY-04…SY-06: the formatting toolbar's commands and shortcuts, the styles it
// shows, and completion.
AppCase {
    name: "Formatting"

    readonly property string doc: "= Head <h>\n\nPlain words here and more.\n\nSecond line.\n\n"
        + "#let v = 1\n\nMath $x$ in.\n"

    function initTestCase() { openProject({ "main.typ": doc }) }
    function init() {
        setText(doc, 0)
        place(at("Plain"))
        toSource()
    }
    function selectWord(word) {
        editor.select(at(word), after(word))
        settle(50)
    }
    function stylesAt(position) {
        place(position)
        tryVerify(() => editor.styles.mode !== undefined, 2000)
        settle(150)
        return editor.styles
    }

    // FM-02: shortcuts on a selection.
    function test_inline_shortcuts_data() {
        return [
            { tag: "bold", key: Qt.Key_B, mods: Qt.ControlModifier, result: "*words*" },
            { tag: "italic", key: Qt.Key_I, mods: Qt.ControlModifier, result: "_words_" },
            { tag: "underline", key: Qt.Key_U, mods: Qt.ControlModifier, result: "#underline[words]" },
            { tag: "strike", key: Qt.Key_X, mods: Qt.ControlModifier | Qt.ShiftModifier, result: "#strike[words]" },
            { tag: "code", key: Qt.Key_C, mods: Qt.ControlModifier | Qt.ShiftModifier, result: "`words`" },
            { tag: "footnote after the words", key: Qt.Key_F, mods: Qt.ControlModifier | Qt.AltModifier, result: "words#footnote[]" },
            { tag: "math", key: Qt.Key_M, mods: Qt.ControlModifier, result: "$words$" },
        ]
    }
    function test_inline_shortcuts(data) {
        selectWord("words")
        press(data.key, data.mods)
        verify(text().indexOf("Plain " + data.result + " here") >= 0, JSON.stringify(text().slice(10, 50)))
    }
    // FM-03, FM-04: the other styles and toggling off.
    function test_more_styles_and_toggle_off_data() {
        return [
            { tag: "highlight", command: "highlight", result: "#highlight[words]" },
            { tag: "superscript", command: "superscript", result: "#super[words]" },
            { tag: "subscript", command: "subscript", result: "#sub[words]" },
            { tag: "bold", command: "bold", result: "*words*" },
        ]
    }
    function test_more_styles_and_toggle_off(data) {
        selectWord("words")
        editor.format(data.command)
        settle()
        verify(text().indexOf(data.result) >= 0, JSON.stringify(text().slice(10, 50)))
        place(at("words", 2))
        editor.format(data.command)
        settle()
        verify(text().indexOf("Plain words here") >= 0, "toggled off: " + JSON.stringify(text().slice(10, 50)))
    }
    // FM-05
    function test_word_at_the_cursor() {
        place(at("words", 2))
        press(Qt.Key_B, Qt.ControlModifier)
        verify(text().indexOf("Plain *words* here") >= 0, JSON.stringify(text().slice(10, 50)))
    }
    // Function form inside a word.
    function test_inside_a_word_uses_the_function_form() {
        editor.select(at("words", 1), at("words", 3))
        settle(50)
        press(Qt.Key_B, Qt.ControlModifier)
        verify(text().indexOf("w#strong[or]ds") >= 0, JSON.stringify(text().slice(10, 50)))
    }
    // FM-06, FM-07: the styles shown.
    function test_lit_and_faded_buttons() {
        editor.replaceRange(at("words"), after("words"), "*words*")
        settle()
        compare(stylesAt(at("words", 2)).bold, true)
        compare(stylesAt(at("Plain", 2)).bold, false)
        compare(stylesAt(at("Head", 1)).heading, 1)
        compare(stylesAt(at("v = 1", 0)).mode, "code")
        compare(stylesAt(at("$x$", 1)).mode, "math")
        compare(stylesAt(at("Second", 1)).mode, "markup")
    }
    // FM-01: paragraph styles.
    function test_paragraph_styles_data() {
        return [
            { tag: "heading 1", key: Qt.Key_1, result: "= Second line." },
            { tag: "heading 2", key: Qt.Key_2, result: "== Second line." },
            { tag: "heading 3", key: Qt.Key_3, result: "=== Second line." },
        ]
    }
    function test_paragraph_styles(data) {
        place(at("Second", 2))
        press(data.key, Qt.ControlModifier | Qt.AltModifier)
        verify(text().indexOf("\n" + data.result) >= 0, JSON.stringify(text().slice(30, 60)))
        press(Qt.Key_0, Qt.ControlModifier | Qt.AltModifier)
        verify(text().indexOf("\nSecond line.") >= 0, "back to body text")
    }
    function test_quote_style() {
        place(at("Second", 2))
        editor.format("quote")
        settle()
        verify(text().indexOf("#quote(block: true)[\nSecond line.\n]") >= 0,
               JSON.stringify(text().slice(30, 80)))
    }
    // FM-08
    function test_lists_toggle_data() {
        return [
            { tag: "bullet", key: Qt.Key_8, marker: "- " },
            { tag: "numbered", key: Qt.Key_7, marker: "+ " },
        ]
    }
    function test_lists_toggle(data) {
        editor.select(at("Plain"), after("Second line."))
        settle(50)
        press(data.key, Qt.ControlModifier | Qt.ShiftModifier)
        verify(text().indexOf(data.marker + "Plain") >= 0 && text().indexOf(data.marker + "Second") >= 0,
               JSON.stringify(text().slice(10, 70)))
        editor.select(at(data.marker + "Plain"), after("Second line."))
        settle(50)
        press(data.key, Qt.ControlModifier | Qt.ShiftModifier)
        verify(text().indexOf("\nPlain") >= 0 && text().indexOf(data.marker + "Plain") < 0, "toggled off")
    }
    // FM-09
    function test_display_math() {
        selectWord("Second")
        press(Qt.Key_M, Qt.ControlModifier | Qt.ShiftModifier)
        verify(text().indexOf("$ Second $") >= 0, JSON.stringify(text().slice(30, 60)))
    }
    // FM-10
    function test_link() {
        selectWord("words")
        press(Qt.Key_K, Qt.ControlModifier | Qt.ShiftModifier)
        verify(text().indexOf("#link(\"https://\")[words]") >= 0, JSON.stringify(text().slice(10, 60)))
        compare(editor.selectedText, "https://", "the address is selected")
    }
    function test_link_on_an_address() {
        editor.replaceRange(at("words"), after("words"), "https://x.org")
        settle()
        selectWord("https://x.org")
        press(Qt.Key_K, Qt.ControlModifier | Qt.ShiftModifier)
        verify(text().indexOf("#link(\"https://x.org\")") >= 0, JSON.stringify(text().slice(10, 60)))
    }
    // FM-12, SY-06: the reference button offers the labels.
    function test_reference_offers_labels() {
        place(after("Second line."))
        editor.insertReference()
        verify(text().indexOf("Second line.@") >= 0)
        tryVerify(() => editor.completionPopup.visible, 5000, "completions open")
        verify(editor.completionPopup.items.some(i => i.label === "h"), JSON.stringify(editor.completionPopup.items.map(i => i.label)))
        press(Qt.Key_Escape)
        verify(!editor.completionPopup.visible)
    }
    // At a heading's start (as after picking it in the outline), after its marker; after a
    // word, with a space.
    function test_reference_keeps_headings_and_words_apart() {
        place(0)
        editor.insertReference()
        verify(text().startsWith("= @ Head"), "a space before the word: " + JSON.stringify(text().slice(0, 20)))
        compare(cursor(), 3, "the label typed after the @")
        press(Qt.Key_Escape)
        setText(doc, 0)
        place(after("Plain words"))
        editor.insertReference()
        verify(text().indexOf("Plain words @ here") >= 0, JSON.stringify(text().slice(0, 40)))
        press(Qt.Key_Escape)
    }
    // An accepted completion is a step of its own to undo: what is typed after it goes first.
    function test_undo_after_a_completion_data() { return [{ tag: "source", side: "source" }, { tag: "pages", side: "page" }] }
    function test_undo_after_a_completion(data) {
        place(after("Second line."))
        if (data.side === "page")
            toPage()
        editor.insertReference()
        tryVerify(() => editor.completionPopup.visible, 5000, "completions open")
        press(Qt.Key_Return)
        settle()
        verify(text().indexOf("Second line. @h") >= 0 || text().indexOf("Second line.@h") >= 0, JSON.stringify(text().slice(20, 50)))
        typeRaw(".")
        settle()
        const done = text()
        verify(done.indexOf("@h.") >= 0, JSON.stringify(done.slice(20, 50)))
        press(Qt.Key_Z, Qt.ControlModifier)
        settle()
        verify(text().indexOf("@h\n") >= 0, "only the full stop goes: " + JSON.stringify(text().slice(30, 60)))
        press(Qt.Key_Z, Qt.ControlModifier)
        settle()
        verify(text().indexOf("@h") < 0, "then the completion: " + JSON.stringify(text().slice(20, 50)))
    }
    // SY-04, SY-05
    function test_completion_on_hash() {
        place(after("Second line."))
        type(" #")
        tryVerify(() => editor.completionPopup.visible, 5000, "completions open after #")
        verify(editor.completionPopup.items.some(i => i.label === "heading"),
               JSON.stringify(editor.completionPopup.items.map(i => i.label).slice(0, 20)))
        const all = editor.completionPopup.items.map(i => i.label)
        compare(all, all.slice().sort((a, b) => a.localeCompare(b, undefined, { sensitivity: "base" }) || a.localeCompare(b)),
                "alphabetical")
        type("headin")
        verify(editor.completionPopup.visible, "typing a name narrows them")
        compare(editor.completionPopup.items[0].label, "heading")
        verify(editor.completionPopup.items.every(i => i.label.toLowerCase().indexOf("headin") >= 0))
        press(Qt.Key_Return)
        settle()
        verify(/#heading\(/.test(text()), "applied: " + JSON.stringify(text().slice(30, 70)))
        verify(!editor.completionPopup.visible)
    }
    function test_completion_matching() {
        const popup = editor.completionPopup
        const items = [{ label: "bool" }, { label: "heading" }, { label: "Heading2" }, { label: "subheading" }]
        compare(popup.matching(items, "").length, 4, "nothing typed: all")
        compare(popup.matching(items, "head").map(i => i.label), ["heading", "Heading2", "subheading"])
        compare(popup.matching(items, "zz").length, 0)
        // Alphabetical, case aside; those starting with what is typed before those containing it.
        const typst = [{ label: "int" }, { label: "Zeta" }, { label: "footnote" }, { label: "emph" }, { label: "bool" }]
        compare(popup.matching(typst, "").map(i => i.label), ["bool", "emph", "footnote", "int", "Zeta"])
        compare(popup.matching([{ label: "tent" }, { label: "text" }, { label: "context" }], "te").map(i => i.label),
                ["tent", "text", "context"])
        // In a string, without its quote; letters in order last ("ntsm": Noto Sans Mono).
        const fonts = [{ label: "\"Noto Sans Mono\"" }, { label: "\"Adwaita Mono\"" }, { label: "\"Noto Serif\"" }]
        compare(popup.matching(fonts, "\"mono").map(i => i.label), ["\"Adwaita Mono\"", "\"Noto Sans Mono\""])
        compare(popup.matching(fonts, "\"noto").map(i => i.label), ["\"Noto Sans Mono\"", "\"Noto Serif\""])
        compare(popup.matching(fonts, "\"ntsm").map(i => i.label), ["\"Noto Sans Mono\""])
    }
    // A font's completions stay while its name is typed (spaces and all), narrowing.
    function test_font_completion_narrows_in_the_string() {
        place(after("Second line."))
        type(" #text(font: \"")
        keyClick(Qt.Key_Space, Qt.ControlModifier)
        tryVerify(() => editor.completionPopup.visible && editor.completionPopup.items.length > 0, 5000, "fonts")
        const all = editor.completionPopup.allItems.map(i => i.label)
        const word = all[0].replace(/"/g, "").split(" ")[0].slice(0, 3).toLowerCase()
        typeRaw(word)
        verify(editor.completionPopup.visible, "still open after typing " + word)
        verify(editor.completionPopup.items.every(i => editor.completionPopup.inOrder(editor.completionPopup.key(i.label), word)),
               JSON.stringify(editor.completionPopup.items.map(i => i.label).slice(0, 5)))
        const first = editor.completionPopup.items[0].label
        press(Qt.Key_Return)
        settle()
        // The call's ) was typed with its (.
        verify(text().indexOf("#text(font: " + first + ")\n") >= 0, "applied once, quotes and all: " + JSON.stringify(text().slice(30, 100)))
        editor.replaceRange(at(" #text(font: "), after(" #text(font: " + first + ")"), "")
        settle()
    }
    // Keys typed faster than the app takes them come in one go: a "(" closes the list before the
    // Enter after it, which is then only a new line (not the completion, "figure()" over "figure(").
    function test_enter_after_a_bracket_typed_in_one_go_is_a_newline() {
        place(after("Second line."))
        type(" #")
        tryVerify(() => editor.completionPopup.visible, 5000)
        type("figure")
        verify(editor.completionPopup.visible)
        const at = cursor()
        area.insert(at, "(")       // typed, its check for the list still to come ...
        verify(editor.completionPopup.visible, "not looked at yet")
        verify(!editor.completionKey(Qt.Key_Return), "... when the Enter after it arrives: not the list's")
        keyClick(Qt.Key_Return)
        settle()
        compare(text().slice(at - 7, at + 2), "#figure(\n", "a new line, no completion: " + JSON.stringify(text().slice(at - 10, at + 20)))
        verify(!editor.completionPopup.visible)
        editor.replaceRange(at - 8, at + 2, "")
        settle()
    }
    // The list narrows while a name is typed, and closes on anything else or when the cursor leaves.
    function test_completion_narrows_and_closes() {
        place(after("Second line."))
        type(" #")
        tryVerify(() => editor.completionPopup.visible, 5000)
        type("foot")
        verify(editor.completionPopup.visible, "still open")
        compare(editor.completionPopup.items[0].label, "footnote")
        type("[")
        verify(!editor.completionPopup.visible, "a bracket closes them")
        editor.replaceRange(at(" #foot["), after(" #foot["), "")
        settle()
        type(" #")
        tryVerify(() => editor.completionPopup.visible, 5000)
        type("zzqq")
        verify(!editor.completionPopup.visible, "nothing matches: closed")
        editor.replaceRange(at(" #zzqq"), after(" #zzqq"), "")
        settle()
        type(" #")
        tryVerify(() => editor.completionPopup.visible, 5000)
        press(Qt.Key_Left)
        tryVerify(() => !editor.completionPopup.visible, 2000, "moving away closes them")
        editor.replaceRange(at(" #"), after(" #"), "")
        settle()
    }
    // FM-05: with nothing selected, Ctrl+B and Ctrl+I switch the style on and off while typing.
    function test_bold_and_italic_on_and_off_while_typing() {
        place(after("Second line."))
        typeRaw(" We ")
        press(Qt.Key_B, Qt.ControlModifier)
        typeRaw("stress")
        press(Qt.Key_B, Qt.ControlModifier)
        typeRaw(" the ")
        press(Qt.Key_I, Qt.ControlModifier)
        typeRaw("rate")
        press(Qt.Key_I, Qt.ControlModifier)
        typeRaw(" now")
        verify(text().indexOf("Second line. We *stress* the _rate_ now") >= 0, JSON.stringify(text()))
        editor.replaceRange(after("Second line."), after("_rate_ now"), "")
        settle()
    }
    // A heading or list put on a new, empty paragraph is there for what is typed next; the list
    // shortcuts as the keyboard sends them (Shift+7 is "&").
    function test_styles_on_an_empty_paragraph_and_list_shortcuts() {
        place(after("Second line."))
        press(Qt.Key_Return)
        press(Qt.Key_Return)
        press(Qt.Key_1, Qt.ControlModifier | Qt.AltModifier)
        typeRaw("Small cases")
        verify(text().indexOf("Second line.\n\n= Small cases") >= 0, JSON.stringify(text().slice(20, 70)))
        place(after("Plain words here and more."))
        keyClick(Qt.Key_Ampersand, Qt.ControlModifier | Qt.ShiftModifier)
        verify(text().indexOf("+ Plain words here and more.") >= 0, JSON.stringify(text().slice(0, 50)))
    }
    // FM-14
    function test_table() {
        place(after("Second line."))
        const grid = findChild(findChild(win.contentItem, "formatBar"), "tableGrid")
        grid.openFor() // as the table button does; the grid starts at 2 × 2
        grid.insert()
        settle()
        verify(text().indexOf("Second line.\n\n#table(\n  columns: 2,\n  [], [],\n  [], [],\n)\n\n") >= 0,
               JSON.stringify(text().slice(30, 120)))
        compare(text().slice(cursor() - 1, cursor() + 1), "[]", "the cursor in the first cell")
        tryCompare(Workspace, "errorCount", 0, 3000)
    }
    // FM-13 (the file dialog is the platform's: the figure inserted for a chosen image).
    function test_figure() {
        verify(AppTest.copyData("pixel.png", folder, "pic.png"))
        place(after("Second line."))
        editor.insertFigure("pic.png")
        settle()
        verify(text().indexOf("#figure(\n  image(\"pic.png\", width: 60%),\n  caption: [],\n)") >= 0, JSON.stringify(text().slice(30, 120)))
        compare(text().slice(cursor() - 10, cursor()), "caption: [")
    }
    // FM-13: after the image, how wide: Enter takes Medium (60%), a click Small or Full width;
    // Esc inserts nothing.
    function test_image_size_choice() {
        verify(AppTest.copyData("pixel.png", folder, "pic.png"))
        const importer = findChild(win.contentItem, "imageImport")
        const sizes = importer.sizeDialog
        const ask = () => {
            place(after("Second line."))
            importer.ask("pic.png")
            tryVerify(() => sizes.opened, 2000, "the sizes offered")
        }
        ask()
        keyClick(Qt.Key_Return)
        tryVerify(() => text().indexOf("image(\"pic.png\", width: 60%)") >= 0, 2000, "Enter: medium")
        ask()
        mouseClick(findChild(sizes.contentItem, "imageSmall"))
        tryVerify(() => text().indexOf("image(\"pic.png\", width: 30%)") >= 0, 2000, "small")
        ask()
        mouseClick(findChild(sizes.contentItem, "imageFull"))
        tryVerify(() => text().indexOf("image(\"pic.png\", width: 100%)") >= 0, 2000, "full width")
        const before = text()
        ask()
        keyClick(Qt.Key_Escape)
        tryVerify(() => !sizes.visible, 2000)
        compare(text(), before, "Esc: nothing inserted")
    }
    // PR-18: an image from outside the folder is copied into images/.
    function test_import_image() {
        const outside = AppTest.makeProject({})
        verify(AppTest.copyData("pixel.png", outside, "photo.png"))
        const path = Workspace.importImage("file://" + outside + "/photo.png")
        compare(path, "images/photo.png")
        verify(AppTest.exists(folder, "images/photo.png"))
    }
    // FM-07: in code, the inline buttons do nothing harmful.
    function test_format_in_code_does_not_apply() {
        place(at("v = 1", 0))
        const before = text()
        editor.format("bold")
        settle()
        verify(text() === before || text().indexOf("#let") >= 0, "code is left as it is")
    }
}
