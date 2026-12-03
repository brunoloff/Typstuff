import QtQuick
import Typstuff

// The right button's menu, on the source and on the pages alike: it edits the source, and asks
// the AI assistant about the selection (docs/ai.md: the answer, and any edit, in the AI panel).
// On a misspelt word, in the source or on the pages, it offers corrections first.
PMenu {
    id: menu
    required property var editor // EditorPane
    // On a misspelt word ({start, end, word}), its corrections and "Add to dictionary" first.
    property var spellItems: []

    function openAt(item, x, y, misspelt) {
        for (const old of spellItems)
            removeItem(old) // destroyed too
        spellItems = misspelt ? spellingItems(misspelt) : []
        spellItems.forEach((made, i) => insertItem(i, made))
        popup(item, x, y)
    }
    function spellingItems(misspelt) {
        const made = Workspace.spelling.suggestions(misspelt.word).map(
            word => item({ text: word }, () => menu.editor.replaceRange(misspelt.start, misspelt.end, word)))
        if (made.length === 0)
            made.push(item({ text: "No suggestions", enabled: false }))
        made.push(item({ objectName: "addToDictionary", iconName: "plus",
                         text: "Add \u201C" + misspelt.word + "\u201D to the dictionary" },
                       () => Workspace.spelling.addWord(misspelt.word)))
        made.push(separator.createObject(null))
        return made
    }
    function item(properties, run) {
        const made = suggestion.createObject(null, properties) as PMenuItem
        if (run)
            made.triggered.connect(run)
        return made
    }
    Component { id: suggestion; PMenuItem { objectName: "suggestion" } }
    Component { id: separator; PMenuSeparator {} }

    PMenuItem { text: "Cut"; iconName: "cut"; shortcutText: "Ctrl+X"; enabled: menu.editor.hasSelection; onTriggered: menu.editor.cut() }
    PMenuItem { text: "Copy"; iconName: "copy"; shortcutText: "Ctrl+C"; enabled: menu.editor.hasSelection; onTriggered: menu.editor.copy() }
    PMenuItem { text: "Paste"; iconName: "clipboard"; shortcutText: "Ctrl+V"; enabled: menu.editor.canPaste; onTriggered: menu.editor.paste() }
    PMenuSeparator {}
    PMenuItem { text: "Select all"; iconName: "fileText"; shortcutText: "Ctrl+A"; onTriggered: menu.editor.selectAll() }
    PMenuSeparator {}
    PMenu {
        objectName: "aiMenu"
        title: "AI assistant"
        iconName: "sparkles"
        PMenuItem { objectName: "aiImprove"; text: "Improve the writing"; iconName: "pencil"; enabled: menu.editor.hasSelection
                    onTriggered: window.askAi("Improve the writing of the selection, keeping its meaning, its language and its markup.") }
        PMenuItem { text: "Shorten"; iconName: "minus"; enabled: menu.editor.hasSelection
                    onTriggered: window.askAi("Shorten the selection, keeping what matters and its markup.") }
        PMenuItem { text: "Fix spelling and grammar"; iconName: "check"; enabled: menu.editor.hasSelection
                    onTriggered: window.askAi("Fix the spelling and grammar in the selection, changing nothing else.") }
        PMenuItem { text: "Translate…"; iconName: "typography"; enabled: menu.editor.hasSelection
                    onTriggered: window.composeAi("Translate the selection into ") }
        PMenuItem { objectName: "aiAskAbout"; text: menu.editor.hasSelection ? "Ask about the selection…" : "Ask…"; iconName: "help"
                    shortcutText: "Ctrl+Shift+A"; onTriggered: window.composeAi("") }
    }

    // The keyboard goes back to the editor, as before the menu opened.
    onClosed: editor.forceEditorFocus()
}
