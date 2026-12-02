.pragma library
.import "Snippets.js" as Snippets

// What the Insert menu and the palette's Insert section put in an article, as Typst that works
// in the project as it is: its own theorem functions when it defines them (ctheorems, lemmify,
// theorion...), else a numbered figure of the theorem's kind (which @label can refer to, "Theorem
// 2") that needs no package. Each is {text, cursor}: the cursor goes `cursor` characters in.

// The inserts, for the Insert menu and the palette: the action each runs (Inserts.qml).
const items = [
    { text: "Theorem", icon: "blockquote", action: "insert-theorem" },
    { text: "Lemma", icon: "blockquote", action: "insert-lemma" },
    { text: "Corollary", icon: "blockquote", action: "insert-corollary" },
    { text: "Definition", icon: "blockquote", action: "insert-definition" },
    { text: "Proof", icon: "check", action: "insert-proof" },
    { text: "Numbered equation, with a label", icon: "mathFunction", action: "insert-equation" },
    { text: "Citation", icon: "book", action: "insert-citation" },
    { text: "Reference to a label", icon: "at", action: "insert-reference" },
    { text: "New bibliography entry…", icon: "plus", action: "insert-bib-entry" },
    { text: "Speaker note", icon: "notes", action: "insert-note" },
    // A deck's (SlideCommands.qml): after the slide the cursor is in.
    { text: "New slide", icon: "file", action: "slide-new" },
    { text: "New slide with a list revealed step by step", icon: "list", action: "slide-new-steps" },
    { text: "New slide with a formula", icon: "mathFunction", action: "slide-new-formula" }
]

// Whether an insert is a deck's (new slides, a speaker note) rather than an article's.
function forDecks(item) { return item.action.startsWith("slide-") || item.action === "insert-note" }

// The inserts in the Insert menu's order, a {separator: true} between an article's and a deck's:
// in a deck its own come first, new slides before the speaker note.
function ordered(deck) {
    const decks = items.filter(forDecks)
    if (deck)
        decks.sort((a, b) => b.action.startsWith("slide-") - a.action.startsWith("slide-"))
    const articles = items.filter(i => !forDecks(i))
    return deck ? decks.concat([{ separator: true }], articles) : articles.concat([{ separator: true }], decks)
}

// The theorem-like parts: their function's name, the word shown, and whether the statement is
// set in italics (as LaTeX's plain style; definitions are upright).
const theorems = {
    theorem: { word: "Theorem", italic: true },
    lemma: { word: "Lemma", italic: true },
    corollary: { word: "Corollary", italic: true },
    definition: { word: "Definition", italic: false }
}

// text with its first "${}" taken out as the cursor's place, the others as Tab's (Snippets.js).
function placed(text) { return Snippets.parse(text) }

// A theorem-like part (name as in `theorems`), the selection (if any) as its statement.
function theorem(name, setup, selected) {
    const body = selected || "${}"
    if (setup.theorems.indexOf(name) >= 0)
        return placed("#" + name + "[" + body + "]")
    const t = theorems[name]
    const statement = t.italic ? "_" + body + "_" : body
    return placed("#figure(kind: \"" + name + "\", supplement: [" + t.word + "], block(width: 100%, align(left)[*"
                  + t.word + " #context counter(figure.where(kind: \"" + name + "\")).display().* " + statement + "]))")
}

// A proof: the project's own `proof`, else "Proof." with a square at the end of its last line.
function proof(setup, selected) {
    const body = selected || "${}"
    if (setup.theorems.indexOf("proof") >= 0)
        return placed("#proof[" + body + "]")
    return placed("#block(width: 100%)[_Proof._ " + body + " #h(1fr) $square$]")
}

// The first label eq-1, eq-2, ... that the project does not use yet.
function freeLabel(prefix, labels) {
    let n = 1
    while (labels.indexOf(prefix + n) >= 0)
        ++n
    return prefix + n
}

// A display equation with a label, numbered: as all the project's are, or by a set rule kept to
// this one when the project numbers none.
function equation(setup, labels, selected) {
    const label = " <${" + freeLabel("eq-", labels) + "}>" // Tab: the label, to name it
    const math = "$ " + (selected || "${}") + " $" + label
    if (setup.equationNumbering)
        return placed(math)
    return placed("#[#set math.equation(numbering: \"(1)\"); " + math + "]")
}

// A citation: `#cite(<` for the bibliography's keys to complete (they close it with `>`).
function citation(before) {
    const space = /\w/.test(before) ? " " : ""
    return { text: space + "#cite(<)", cursor: space.length + "#cite(<".length }
}

// A speaker note: a comment line of its own, `// NOTE: `, after the cursor's line unless that
// line is empty. lineText is that line; the result goes at its end.
function speakerNote(lineText) {
    const note = "// NOTE: "
    if (lineText.trim() === "")
        return { text: note, cursor: note.length, replaceLine: true }
    return { text: "\n" + note, cursor: note.length + 1, replaceLine: false }
}

// A table of rows × columns empty cells (the toolbar's size grid), the cursor in the first.
function table(rows, columns) {
    if (rows < 1 || columns < 1)
        return null
    const row = "  " + Array(columns).fill("[]").join(", ") + ",\n"
    const text = "#table(\n  columns: " + columns + ",\n" + row.repeat(rows) + ")"
    return { text: text, cursor: text.indexOf("[]") + 1 }
}

// A link from the toolbar's link popover: to an address (https:// added to one typed without a
// scheme, as the link card does; a label as <name> stays a label), showing text (its brackets
// escaped), or the address itself when there is none. The cursor goes after it. Null for no
// address.
function link(address, text) {
    const to = address.trim()
    if (to === "")
        return null
    const label = /^<[\w\-.:]+>$/.test(to)
    const destination = label ? to : "\"" + (/^[a-z][a-z0-9+.\-]*:/i.test(to) ? to : "https://" + to).replace(/["\\]/g, "\\$&") + "\""
    const written = text.trim() === "" && !label ? "#link(" + destination + ")" : "#link(" + destination + ")[" + text.replace(/[\[\]]/g, "\\$&") + "]"
    return { text: written, cursor: written.length }
}
