import QtQuick
import QtTest
import PeerType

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

    function test_misspelt_prose_is_underlined() {
        setText(start)
        tryVerify(() => misspelt().indexOf("sentense") >= 0, 5000, JSON.stringify(misspelt()))
        compare(JSON.stringify(misspelt()), JSON.stringify(["sentense"]), "raw text, math and code are left out")
        tryVerify(() => findChild(editor, "spellingWave") !== null, 2000, "a wavy line in the source")
        tryVerify(() => spelling().pageAreas.length > 0, 5000, "and on the pages")
        tryVerify(() => findChild(preview, "pageSpellingWave") !== null, 3000)
        compare(Workspace.spelling.language, "en_US")
    }
    // A corrected word goes; a new one comes, a moment after typing.
    function test_checked_again_after_typing() {
        setText(start)
        tryVerify(() => spelling().words.length === 1, 5000, JSON.stringify(misspelt()))
        place(after("a mistake"))
        type(" Anothr")
        tryVerify(() => misspelt().indexOf("Anothr") >= 0, 5000, JSON.stringify(misspelt()))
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
}
