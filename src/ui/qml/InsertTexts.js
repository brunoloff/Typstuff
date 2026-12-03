.pragma library
.import "Snippets.js" as Snippets

// What the Insert menu and the palette's Insert section put in an article, as Typst that works
// in the project as it is: its own theorem functions when it defines them (ctheorems, lemmify,
// theorion, or its own `#let theorem(...)`, called with its parameters), else a numbered figure of
// the theorem's kind (which @label can refer to, "Lemma 2") that needs no package. Each is
// {text, cursor, stops?}: the cursor goes `cursor` characters in, Tab to the stops (a label's).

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
    { text: "New slide", icon: "filePlus", action: "slide-new" },
    { text: "New slide with a list revealed step by step", icon: "list", action: "slide-new-steps" },
    { text: "New slide with a formula", icon: "mathFunction", action: "slide-new-formula" }
]

// Whether an insert is a deck's (new slides, a speaker note) rather than an article's.
function forDecks(item) { return item.action.startsWith("slide-") || item.action === "insert-note" }
// Whether an insert is an article's alone (theorems and proofs), which a deck does not offer.
function forArticles(item) {
    return ["insert-theorem", "insert-lemma", "insert-corollary", "insert-definition", "insert-proof"].indexOf(item.action) >= 0
}

// The inserts in the Insert menu's order. In a deck its own come first, new slides before the
// speaker note, then a {separator: true} and what both have (an equation, citations,
// references); in an article only an article's (new slides and notes are a deck's).
function ordered(deck) {
    if (!deck)
        return items.filter(i => !forDecks(i))
    const decks = items.filter(forDecks)
    decks.sort((a, b) => b.action.startsWith("slide-") - a.action.startsWith("slide-"))
    return decks.concat([{ separator: true }], items.filter(i => !forDecks(i) && !forArticles(i)))
}

// The theorem-like parts: their function's name, the word shown, whether the statement is set
// in italics (as LaTeX's plain style; definitions are upright), and their labels' prefix.
const theorems = {
    theorem: { word: "Theorem", italic: true, prefix: "thm:" },
    lemma: { word: "Lemma", italic: true, prefix: "lem:" },
    corollary: { word: "Corollary", italic: true, prefix: "cor:" },
    definition: { word: "Definition", italic: false, prefix: "def:" }
}

// text with its first "${}" taken out as the cursor's place, the others as Tab's (Snippets.js),
// the last one just after it: Tab out of the insert, then a plain Tab.
function placed(text) { return Snippets.parse(text + "${}") }

// How the project's own functions make this part: {name, helper, kind} (kind: the argument
// that names it when another function makes it, `kind: "Lemma"` in `theorem(kind: "Lemma")`), or null when
// they do not (then a numbered figure of its kind does).
function ownCall(name, setup) {
    const helpers = setup.helpers || {}
    if (setup.theorems.indexOf(name) >= 0)
        return { name: name, helper: helpers[name] || {}, kind: "" }
    const t = theorems[name]
    const other = setup.theorems.find(n => theorems[n] !== undefined && (helpers[n] || {}).kind)
    if (other === undefined)
        return null
    const h = helpers[other]
    return { name: other, helper: h, kind: h.kind + ": \"" + (h.capitalKind ? t.word : name) + "\"" }
}

// The label after a part that can be referred to: its prefix and the first number free, the
// number a Tab stop (to name it) unless the statement was given (then the cursor goes after).
function labelAfter(name, labels, given) {
    const prefix = theorems[name].prefix
    const n = freeLabel(prefix, labels).slice(prefix.length)
    return " <" + prefix + (given ? n : "${" + n + "}") + ">"
}

// A theorem-like part (name as in `theorems`), the selection (if any) as its statement, with a
// label to refer to it by when what makes it can be referred to (labels: the project's). A
// project's function with a parameter for the part's name has it as `none`, which Tab goes to
// after the statement (typing a quote there makes it a name: `name: "Kac"`).
function theorem(name, setup, selected, labels) {
    const own = ownCall(name, setup)
    if (own !== null) {
        const named = own.helper.named && !selected ? own.helper.named + ": ${2:none}" : ""
        const args = [own.kind, named].filter(a => a !== "")
        const before = (own.helper.before || []).map(() => "[" + (selected ? "" : "${}") + "]").join("")
        const label = own.helper.referable === false ? "" : labelAfter(name, labels || [], selected !== "")
        return placed("#" + own.name + (args.length > 0 ? "(" + args.join(", ") + ")" : "") + before
                      + "[" + (selected || (named ? "${1:}" : "${}")) + "]" + label)
    }
    const body = selected || "${}"
    const t = theorems[name]
    const statement = t.italic ? "#emph[" + body + "]" : body
    return placed("#figure(kind: \"" + name + "\", supplement: [" + t.word + "], block(width: 100%, align(left)[*"
                  + t.word + " #context counter(figure.where(kind: \"" + name + "\")).display().* " + statement + "]))"
                  + labelAfter(name, labels || [], selected !== ""))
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

// A new bibliography entry's key from its first author's surname and the year, as people
// name them ("Lovász, László and Winkler, Peter", 1995: "lovasz1995"): the surname before the
// first author's comma, else the last word of the name; letters only, accents dropped.
function suggestedKey(author, year) {
    const first = author.split(/\s+and\s+/)[0].trim()
    const surname = first.indexOf(",") >= 0 ? first.split(",")[0] : first.split(/\s+/).pop()
    const letters = surname.normalize("NFD").replace(/[^A-Za-z]/g, "").toLowerCase()
    return letters === "" ? "" : letters + year.replace(/[^0-9]/g, "")
}

// A new entry's citation typed between `before` and `after` (a character each, or ""): a space
// before it after a word ("see@knuth" reads as one word) and after it before one ("@knuthand"
// would be another key).
function citeBetween(before, after, key) {
    const word = /[A-Za-z0-9_\u00C0-\uFFFF]/ // letters with accents too (no \p{L} in Qt's regexes)
    return (word.test(before) ? " " : "") + "@" + key + (word.test(after) ? " " : "")
}
// Why a citation does not go at the cursor in this mode (the toolbar's: "markup", "math",
// "code", "raw"), or "" where it can: `@key` in a formula or in code is not a citation.
function notCitedIn(mode) {
    return ({ math: "the cursor is in math", code: "the cursor is in code", raw: "the cursor is in raw text" })[mode] ?? ""
}

// The fields a new entry of each type is asked for besides author, title and year.
const bibFields = {
    article: ["journal", "pages"],
    book: ["publisher"],
    inproceedings: ["booktitle", "pages"],
    incollection: ["booktitle", "publisher", "pages"]
}
function bibFieldsOf(type) { return bibFields[type] || [] }

// A speaker note: a comment line of its own, `// NOTE: `, after the cursor's line unless that
// line is empty. lineText is that line; the result goes at its end.
function speakerNote(lineText) {
    const note = "// NOTE: "
    if (lineText.trim() === "")
        return { text: note, cursor: note.length, replaceLine: true }
    return { text: "\n" + note, cursor: note.length + 1, replaceLine: false }
}

// A table of rows × columns empty cells (the toolbar's size grid), the cursor in the first, Tab
// to the next one (row by row), then out of the table.
function table(rows, columns) {
    if (rows < 1 || columns < 1)
        return null
    const row = "  " + Array(columns).fill("[${}]").join(", ") + ",\n"
    return placed("#table(\n  columns: " + columns + ",\n" + row.repeat(rows) + ")")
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
