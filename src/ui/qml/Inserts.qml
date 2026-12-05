import QtQuick
import Typstuff
import "InsertTexts.js" as InsertTexts
import "LatexInserts.js" as LatexInserts
import "SlideText.js" as SlideText
import "SlideEdits.js" as SlideEdits
import "BlockPlaces.js" as BlockPlaces
import "Snippets.js" as Snippets

// The Insert menu's and the palette's inserts (InsertTexts.js says what each writes), made at the
// editor's cursor in one edit, the selection (if any) going inside. They work from either side:
// the source and the pages share the cursor. New slides and the commands on slides ("slide-...")
// are SlideCommands'.
QtObject {
    id: inserts
    required property var editor // EditorPane

    required property BibEntryDialog bibDialog // an item's, which a window shows

    readonly property SlideCommands slides: SlideCommands { editor: inserts.editor }

    // Runs an "insert-..." or a slide's action; false for any other.
    function run(action) {
        if (editor.path === "")
            return false
        if (action.startsWith("slide-"))
            return slides.run(action)
        if (!action.startsWith("insert-"))
            return false
        const name = action.slice("insert-".length)
        const setup = Workspace.articleSetup()
        const selected = editor.hasSelection ? editor.selectedText.replace(/\u2029/g, "\n") : ""
        if (editor.language.id === "latex")
            return latex(name, setup, selected)
        if (name === "proof")
            block(InsertTexts.proof(setup, selected))
        else if (name === "equation")
            inline(InsertTexts.equation(setup, labels(), selected))
        else if (name === "citation")
            citation()
        else if (name === "reference")
            editor.insertReference()
        else if (name === "bib-entry")
            bibDialog.open()
        else if (name === "note")
            note()
        else if (name === "ai" || name === "ai-conversation")
            ai(name, selected)
        else
            block(InsertTexts.theorem(name, setup, selected, labels()))
        return true
    }
    function block(insert) { editor.insertBlock(insert.text, insert.cursor, insert.stops) }
    // LaTeX's (LatexInserts.js); false for an insert it has none of (an AI question).
    function latex(name, setup, selected) {
        if (name === "proof")
            latexBlock(LatexInserts.proof(setup, selected))
        else if (name === "equation")
            inline(LatexInserts.equation(labels(), selected))
        else if (name === "citation")
            citation()
        else if (name === "reference")
            editor.insertReference()
        else if (name === "bib-entry")
            bibDialog.open()
        else if (name === "note")
            note()
        else if (InsertTexts.theorems[name] !== undefined)
            latexBlock(LatexInserts.theorem(name, setup, selected, labels()))
        else if (name === "ai" || name === "ai-conversation")
            ai(name, selected)
        else
            return false
        return true
    }
    // A LaTeX insert, after the line its document needs before \begin{document} (in this file).
    function latexBlock(insert) {
        preamble(insert.preamble)
        block(insert)
    }
    function preamble(line) {
        const edit = LatexInserts.preambleEdit(editor.textRange(0, editor.length), line)
        if (edit)
            editor.replaceRange(edit.at, edit.at, edit.text)
    }
    // A numbered equation, often part of a sentence: at the cursor, apart from the words around
    // it (BlockPlaces.inlinePlace); on an empty line or a heading's, as a block.
    function inline(insert) {
        const place = BlockPlaces.inlinePlace(editor.textRange(0, editor.length), editor.selectionStart, editor.selectionEnd)
        if (!place) {
            block(insert)
            return
        }
        editor.select(place.from, place.to)
        editor.insertAt(place.before + insert.text + place.after, place.before.length + insert.cursor,
                        Snippets.shifted(insert.stops, place.before.length))
    }
    // An AI question at the cursor, or a conversation as a block of its own, the selection its
    // text; on the pages, the dock shows it to write and send (AiCard).
    // In LaTeX, \ai{…} and \aiconversation{…}, typstuff.sty loaded (and written into the project).
    function ai(name, selected) {
        const latex = editor.language.id === "latex"
        if (latex) { // the package first: the build \usepackage brings on finds it
            Workspace.provideLatexAiPackage()
            preamble("\\usepackage{typstuff}")
        }
        const text = latex ? "\\" + name.replace("-", "") + "{" + selected + "}" : "#" + name + "[" + selected + "]"
        if (name === "ai")
            editor.insertAt(text, text.length - 1)
        else
            editor.insertBlock(text, text.length - 1)
    }
    // The labels the project has, for a new one that is not among them.
    function labels() { return Workspace.outline.filter(e => e.kind === "label").map(e => e.text) }
    // #cite(< (LaTeX's \cite{}) at the cursor, the bibliography's keys offered to complete it.
    function citation() {
        const before = editor.textRange(editor.selectionStart - 1, editor.selectionStart)
        const insert = editor.language.id === "latex" ? LatexInserts.filled("\\cite", before) : InsertTexts.citation(before)
        editor.insertAt(insert.text, insert.cursor)
        Workspace.complete(editor.path, editor.cursorPosition, true)
    }
    // A speaker note on a line of its own: in a slide at the end of its body (not in the middle
    // of a list), elsewhere the cursor's line when it is empty, else after it.
    function note() {
        const list = slides.slides()
        const i = SlideText.slideAt(list, editor.cursorPosition)
        if (i >= 0) {
            slides.apply(SlideEdits.speakerNote(slides.text(), list[i], editor.language.id))
            return
        }
        const at = editor.selectionEnd
        const lineStart = editor.textRange(0, at).lastIndexOf("\n") + 1
        const rest = editor.textRange(at, editor.length)
        const lineEnd = at + (rest.indexOf("\n") < 0 ? rest.length : rest.indexOf("\n"))
        const line = editor.textRange(lineStart, lineEnd)
        const insert = editor.language.id === "latex"
                     ? LatexInserts.speakerNote(line, LatexInserts.inFrame(editor.textRange(0, at), at))
                     : InsertTexts.speakerNote(line)
        const from = insert.replaceLine ? lineStart : lineEnd
        editor.replaceRange(from, lineEnd, insert.text)
        editor.setCursor(from + insert.cursor)
        editor.forceEditorFocus()
    }
}
