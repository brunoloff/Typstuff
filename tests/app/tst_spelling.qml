import QtQuick
import QtTest
import Typstuff

// ED-29: misspelt words of the prose underlined in the source and on the pages, corrected or
// added to the dictionary from the right button's menu; off in the settings. Needs Hunspell
// and an English dictionary (skipped without).
AppCase {
    name: "Spelling"

    readonly property string start: "= Notes\n\nThis sentense has a mistake.\n\n`wrod` in raw, $x y$ and #lorem(3).\n"

    function initTestCase() {
        openProject({ "main.typ": start }, "main.typ")
    }
    function init() {
        if (!Workspace.spelling.available)
            skip("no Hunspell or no en_US dictionary")
        Workspace.settings.spellCheck = true
        toSource()
    }
    function spelling() { return editor.spelling }
    // The words underlined (a copy: the list is replaced on each check).
    function misspelt() { return spelling().words.map(w => text().slice(w.start, w.end)) }

    // Words past a text made shorter go at once, and another project's file of the same name
    // starts with none of this one's: their marks never ask where text no longer is.
    function test_no_words_of_an_older_text() {
        setText("= Notes\n\n" + "Some words ".repeat(30) + "and a sentense at the end.\n")
        tryVerify(() => misspelt().indexOf("sentense") >= 0, 5000, JSON.stringify(misspelt()))
        failOnWarning(/out of range/)
        editor.replaceRange(0, editor.length, "= Notes\n")
        compare(spelling().words.length, 0, "the word past the end went with the text")
        setText(start)
        tryVerify(() => misspelt().indexOf("sentense") >= 0, 5000)
        const other = AppTest.makeProject({ "main.typ": "= Short\n" })
        const mine = folder
        verify(Workspace.openFolder(other))
        tryVerify(() => text() === "= Short\n", 5000)
        compare(spelling().words.length, 0, "none of the other project's")
        verify(Workspace.openFolder(mine))
        tryVerify(() => text() === start, 5000)
        openFile("main.typ")
    }
    function test_misspelt_prose_is_underlined() {
        setText(start)
        tryVerify(() => misspelt().indexOf("sentense") >= 0, 5000, JSON.stringify(misspelt()))
        compare(JSON.stringify(misspelt()), JSON.stringify(["sentense"]), "raw text, math and code are left out")
        tryVerify(() => findChild(editor, "spellingWave") !== null, 2000, "a wavy line in the source")
        tryVerify(() => spelling().pageAreas.length > 0, 5000, "and on the pages")
        tryVerify(() => findChild(preview, "pageSpellingWave") !== null, 3000)
        compare(Workspace.spelling.language, "en_US")
    }
    // The wavy line follows its word when the lines wrap anew (a wider side panel).
    function test_wavy_line_follows_a_new_wrap() {
        win.showPanel("files")
        setText("= Notes\n\n" + "Some words ".repeat(20) + "and a sentense here.\n")
        tryVerify(() => misspelt().indexOf("sentense") >= 0, 5000, JSON.stringify(misspelt()))
        const where = () => area.positionToRectangle(at("sentense"))
        const wave = () => findChild(editor, "spellingWave")
        tryVerify(() => wave() !== null, 2000)
        const width = Workspace.settings.sidePanelWidth
        const before = where()
        Workspace.settings.sidePanelWidth = width + 200
        tryVerify(() => where().y !== before.y || where().x !== before.x, 3000, "the line wrapped anew")
        tryVerify(() => wave().x === where().x && wave().y === where().y + where().height - 3, 2000,
                  "under the word: " + wave().x + "," + wave().y + " " + JSON.stringify(where()))
        Workspace.settings.sidePanelWidth = width
    }
    // A corrected word goes; a new one comes, a moment after typing.
    function test_checked_again_after_typing() {
        setText(start)
        tryVerify(() => spelling().words.length === 1, 5000, JSON.stringify(misspelt()))
        place(after("a mistake"))
        type(" Anothr")
        tryVerify(() => misspelt().indexOf("Anothr") >= 0, 5000, JSON.stringify(misspelt()))
    }
    // ED-29: F7 and Shift+F7 select the next and the previous misspelt word, round the text's
    // ends; from the pages too (the cursor is shared).
    function test_f7_goes_through_the_misspelt_words() {
        setText("= Notes\n\nOne mistaek here and anothr there.\n")
        tryVerify(() => spelling().words.length === 2, 5000, JSON.stringify(misspelt()))
        place(0)
        press(Qt.Key_F7)
        compare(editor.selectedText, "mistaek")
        press(Qt.Key_F7)
        compare(editor.selectedText, "anothr")
        press(Qt.Key_F7)
        compare(editor.selectedText, "mistaek", "round the end")
        press(Qt.Key_F7, Qt.ShiftModifier)
        compare(editor.selectedText, "anothr", "Shift+F7: back round the start")
        toPage()
        press(Qt.Key_F7)
        compare(editor.selectedText, "mistaek", "from the pages")
        toSource()
    }
    // With no misspelt word F7 leaves the cursor and says so.
    function test_f7_with_no_misspelt_word() {
        setText("= Notes\n\nAll is right here.\n")
        tryVerify(() => spelling().checkedText === text() && spelling().words.length === 0, 5000, JSON.stringify(misspelt()))
        place(at("right"))
        press(Qt.Key_F7)
        compare(cursor(), at("right"), "nowhere to go")
        compare(editor.selectedText, "")
        compare(findChild(editor, "toast").text, "No misspelt words in this file")
    }
    // The right button on a misspelt word offers corrections; one replaces the word.
    function test_correct_from_the_menu() {
        setText(start)
        tryVerify(() => spelling().words.length === 1, 5000, JSON.stringify(misspelt()))
        const menu = editor.contextMenu
        menu.openAt(area, 0, 0, spelling().wordAt(at("sentense", 3)))
        tryVerify(() => menu.opened, 2000)
        let fix = null
        for (let i = 0; i < menu.count; ++i)
            if (menu.itemAt(i).text === "sentence")
                fix = menu.itemAt(i)
        verify(fix !== null, "suggested")
        fix.triggered()
        menu.close()
        verify(text().indexOf("This sentence has") >= 0, text())
        tryVerify(() => spelling().words.length === 0, 5000, JSON.stringify(misspelt()))
        menu.openAt(area, 0, 0, null)
        compare(menu.itemAt(0).text, "Cut", "no corrections off a misspelt word")
        menu.close()
    }
    // A word added to the dictionary is taken as right from then on, and kept.
    function test_add_to_the_dictionary() {
        setText("= Notes\n\nZorblax is a name.\n")
        tryVerify(() => misspelt().indexOf("Zorblax") >= 0, 5000)
        const menu = editor.contextMenu
        menu.openAt(area, 0, 0, spelling().wordAt(at("Zorblax")))
        let add = null
        for (let i = 0; i < menu.count; ++i)
            if (menu.itemAt(i).objectName === "addToDictionary")
                add = menu.itemAt(i)
        verify(add !== null)
        add.triggered()
        menu.close()
        tryVerify(() => spelling().words.length === 0, 5000, JSON.stringify(misspelt()))
        verify(AppTest.readFile(AppTest.dataFolder(), "words.txt").indexOf("Zorblax") >= 0)
    }
    // Many words are placed on the pages a few at a time (not all in one go after a compile):
    // all of them come, and none once checking is off.
    function test_many_words_on_the_pages() {
        const many = 60
        let t = "= Notes\n\n"
        for (let i = 0; i < many; ++i)
            t += "Wrod" + String.fromCharCode(97 + i % 26) + String.fromCharCode(97 + Math.floor(i / 26)) + "x is here.\n\n"
        setText(t)
        tryVerify(() => spelling().words.length === many, 5000, JSON.stringify(misspelt()))
        tryVerify(() => spelling().pageAreas.length >= many, 5000, "placed: " + spelling().pageAreas.length)
        Workspace.settings.spellCheck = false
        tryVerify(() => spelling().pageAreas.length === 0, 2000, "taken off the pages")
        Workspace.settings.spellCheck = true
    }
    // Off in the settings: nothing is underlined.
    function test_off_in_the_settings() {
        setText(start)
        tryVerify(() => spelling().words.length === 1, 5000, JSON.stringify(misspelt()))
        Workspace.settings.spellCheck = false
        tryVerify(() => spelling().words.length === 0, 2000, JSON.stringify(misspelt()))
        tryVerify(() => findChild(editor, "spellingWave") === null, 2000)
        Workspace.settings.spellCheck = true
        tryVerify(() => spelling().words.length === 1, 5000, JSON.stringify(misspelt()))
    }
    // A language without a dictionary here falls back to English.
    function test_language_without_a_dictionary() {
        setText("#set text(lang: \"xx\")\n= Notes\n\nThis sentense.\n")
        tryVerify(() => misspelt().indexOf("sentense") >= 0, 5000)
        compare(Workspace.spelling.language, "en_US")
    }
    // A British text with only an American dictionary: checked in en_US, and a toast says so
    // once (not again as the text is checked again); a text that sets no language says nothing.
    function test_a_missing_dictionary_is_said_once() {
        const toast = findChild(editor, "toast")
        setText("= Notes\n\nThis sentense.\n")
        tryVerify(() => misspelt().indexOf("sentense") >= 0, 5000)
        compare(Workspace.spelling.missing, "", "no language set: nothing missing")
        toast.shown = false
        setText("#set text(lang: \"en\", region: \"gb\")\n= Notes\n\nThis sentense, colour.\n")
        tryCompare(Workspace.spelling, "missing", "en_GB", 5000)
        compare(Workspace.spelling.language, "en_US")
        tryVerify(() => toast.shown && toast.text.indexOf("No en-GB dictionary") === 0, 2000, toast.text)
        verify(toast.text.indexOf("uses en-US") > 0, toast.text)
        toast.shown = false
        place(after("colour."))
        type(" Mor wrds.")
        tryVerify(() => misspelt().indexOf("wrds") >= 0, 5000)
        wait(300)
        verify(!toast.shown, "said once")
    }
}
