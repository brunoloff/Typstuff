.pragma library
.import "PaletteCommands.js" as PaletteCommands

// Help → Keyboard shortcuts: every key the app has, grouped. Read from where the keys are
// given: the menus' rows (each menu a group, its submenus too, the mouse's included), then the
// palette's commands that no menu has, then the keys only the toolbar's tips and the text
// itself tell of.

// Keys no menu or command lists.
const toolbar = [
    { text: "Bold", keys: "Ctrl+B" }, { text: "Italic", keys: "Ctrl+I" }, { text: "Underline", keys: "Ctrl+U" },
    { text: "Strikethrough", keys: "Ctrl+Shift+X" }, { text: "Code", keys: "Ctrl+Shift+C" },
    { text: "Math", keys: "Ctrl+M" }, { text: "Display math", keys: "Ctrl+Shift+M" },
    { text: "Link", keys: "Ctrl+Shift+K" }, { text: "Footnote", keys: "Ctrl+Alt+F" }
]
const inText = [
    { text: "Completions; in a call, its parameters", keys: "Ctrl+Space" },
    { text: "The next place to fill in an insert or a new slide, then out of it", keys: "Tab" },
    { text: "Go to the definition", keys: "F12 or Ctrl+click" },
    { text: "The next and the previous error (while a label's references are listed: reference)", keys: "F8, Shift+F8" },
    { text: "A paragraph up or down", keys: "Ctrl+Up, Ctrl+Down" },
    { text: "The next or the previous slide, past its steps", keys: "Ctrl+PgDown, Ctrl+PgUp" },
    { text: "The next or the previous area: rail, panel, source, pages", keys: "F6, Shift+F6" },
    { text: "Back, forward", keys: "Alt+Left, Alt+Right" }
]

// The rows ({group, text, keys}): menus [{title, rows: [{text, keys}]}] first, each row once.
function rows(menus) {
    const out = []
    const listed = new Set()
    const add = (group, list) => {
        for (const r of list)
            if (r.keys && !listed.has(r.text + r.keys)) {
                listed.add(r.text + r.keys)
                out.push({ group: group, text: r.text, keys: r.keys })
            }
    }
    for (const m of menus)
        add(m.title, m.rows)
    const keysListed = new Set(out.map(r => r.keys))
    add("Commands", PaletteCommands.commands.filter(c => !keysListed.has(c.keys)))
    add("Formatting", toolbar)
    add("In the text", inText)
    return out
}
