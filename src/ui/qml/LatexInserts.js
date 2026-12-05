.pragma library
.import "Snippets.js" as Snippets
.import "InsertTexts.js" as InsertTexts

// What the Insert menu and the palette put in a LaTeX article (InsertTexts.js has Typst's):
// amsthm's theorems and proofs, numbered equations with a label, citations, references, figures
// and beamer's notes. Each is {text, cursor, stops?} as Snippets.parse gives it, with `preamble`
// when the document needs a line before \begin{document} for it (a \newtheorem, a package).

// text's places as Snippets.parse reads them, a last one just after it: Tab out of the insert.
function placed(text) { return Snippets.parse(text + "${}") }

// The line to add before \begin{document} in text for an insert's preamble, as an edit {at,
// text}; null when the text has it already or has no \begin{document} (another file's).
function preambleEdit(text, line) {
    const at = text.indexOf("\\begin{document}")
    if (!line || at < 0 || text.slice(0, at).indexOf(line) >= 0)
        return null
    return { at: at, text: line + "\n" }
}

// A theorem-like environment (InsertTexts.theorems' names), the selection (if any) its
// statement, labelled with its prefix's first free number: the statement first, then Tab to the
// label's number. Defined by \newtheorem where the project does not define it.
function theorem(name, setup, selected, labels) {
    const t = InsertTexts.theorems[name]
    const n = InsertTexts.freeLabel(t.prefix, labels || []).slice(t.prefix.length)
    const label = t.prefix + (selected ? n : "${2:" + n + "}")
    const insert = placed("\\begin{" + name + "}\\label{" + label + "}\n" + (selected || "${1:}")
                          + "\n\\end{" + name + "}")
    if (setup.theorems.indexOf(name) < 0)
        insert.preamble = "\\newtheorem{" + name + "}{" + t.word + "}"
    return insert
}

// amsthm's proof (loaded where the project does not load it).
function proof(setup, selected) {
    const insert = placed("\\begin{proof}\n" + (selected || "${}") + "\n\\end{proof}")
    if (!setup.amsthm)
        insert.preamble = "\\usepackage{amsthm}"
    return insert
}

// A numbered equation, the label's number a Tab stop after its formula.
function equation(labels, selected) {
    const n = InsertTexts.freeLabel("eq:", labels || []).slice(3)
    return placed("\\begin{equation}\n  " + (selected || "${1:}") + "\n  \\label{eq:${2:" + n + "}}\n\\end{equation}")
}

// A command whose argument the completions fill (\cite{}, \ref{}): tied to the word before
// (`see~\cite{…}`), the cursor in its braces.
function filled(command, before) {
    const tie = /\w/.test(before) ? "~" : ""
    return { text: tie + command + "{}", cursor: tie.length + command.length + 1 }
}

// A new entry's citation typed between `before` and `after` (a character each, or "").
function citeBetween(before, after, key) {
    const word = /[A-Za-z0-9_\u00C0-\uFFFF]/
    return (word.test(before) ? "~" : "") + "\\cite{" + key + "}" + (word.test(after) ? " " : "")
}

// Whether a position of text is inside a beamer frame.
function inFrame(text, at) {
    const before = text.slice(0, at)
    return before.lastIndexOf("\\begin{frame}") > before.lastIndexOf("\\end{frame}")
}

// A speaker's note: beamer's \note{} in a frame, else a comment line `% NOTE: ` (after the
// cursor's line unless it is empty). lineText is that line; the result goes at its end.
function speakerNote(lineText, frame) {
    const note = frame ? "\\note{}" : "% NOTE: "
    const inside = frame ? note.length - 1 : note.length
    if (lineText.trim() === "")
        return { text: note, cursor: inside, replaceLine: true }
    return { text: "\n" + note, cursor: inside + 1, replaceLine: false }
}

// An imported image as a floating figure (graphicx loaded where it is not), the cursor in its
// caption. width: a share of the text's ("60%").
function figure(image, width, setup) {
    const share = (parseFloat(width ?? "60%") / 100).toString()
    const text = "\\begin{figure}[htbp]\n  \\centering\n  \\includegraphics[width=" + share
               + "\\linewidth]{" + image + "}\n  \\caption{}\n\\end{figure}"
    return { text: text, cursor: text.indexOf("\\caption{") + "\\caption{".length,
             preamble: setup.graphicx ? "" : "\\usepackage{graphicx}" }
}
