# typstuff — features

Everything typstuff does, as an inventory for testing. Each feature has an ID (for test names
and bug reports), how to trigger it, and what should happen. "Page side" means the cursor is
active on the rendered pages; "source side" means it is active in the source editor.

Status: written 2026-11-27, at version 0.1.0.

Each row also says how it applies to LaTeX (in a build with LaTeX's engine): "LaTeX: the same."
where nothing differs, else what does; beamer's are "Beamer:".

Which tests cover each feature, and the manual checks for the rest: [testing.md](testing.md).

## Contents

1. [Projects and files](#1-projects-and-files)
2. [Source editor](#2-source-editor)
3. [Syntax colouring and completion](#3-syntax-colouring-and-completion)
4. [Compiling and the preview](#4-compiling-and-the-preview)
5. [The shared cursor and the active side](#5-the-shared-cursor-and-the-active-side)
6. [Editing on the pages](#6-editing-on-the-pages)
7. [Math lens](#7-math-lens)
8. [Link card](#8-link-card)
9. [Formatting toolbar and shortcuts](#9-formatting-toolbar-and-shortcuts)
10. [Layouts, panels and zoom](#10-layouts-panels-and-zoom)
11. [Navigation: outline, search, palette, problems](#11-navigation-outline-search-palette-problems)
12. [Live sessions](#12-live-sessions)
13. [Other people's cursors](#13-other-peoples-cursors)
14. [Committing: the scribe, autosave, save and push](#14-committing-the-scribe-autosave-save-and-push)
15. [Changes from outside and conflicts](#15-changes-from-outside-and-conflicts)
16. [Authorship](#16-authorship)
17. [History](#17-history)
18. [Settings, environment and launch](#18-settings-environment-and-launch)
19. [Page-side editing widgets and the dock](#19-page-side-editing-widgets-and-the-dock)
20. [Performance guarantees](#20-performance-guarantees)
21. [AI assistant](#21-ai-assistant)
22. [Slide decks](#22-slide-decks)
23. [Bug reports](#23-bug-reports)

---

## 1. Projects and files

| ID | Feature | How | Expected |
|---|---|---|---|
| PR-01 | Welcome screen | Start without a project | Open folder, Clone repository, Join with a code, and a Recent list. New project (first): a Typst document, or in a build with LaTeX's engine a LaTeX article (`main.tex`: article, geometry, amsmath, graphicx, hyperref, a title and a section), written into an empty folder (made when missing), which opens; a folder with files is refused with a message. The tagline names LaTeX too |
| PR-02 | Open a folder | Ctrl+O, File → Open project…, Welcome → Open folder | The folder opens; its last commit is the session's starting text; uncommitted working-tree changes count as your edits. LaTeX: the same. |
| PR-03 | Open a folder inside a repository | Open a subfolder of a git checkout | Works on that folder only (paths relative to it); commits replace only that folder's files. LaTeX: the same. |
| PR-04 | Folder without git | Open a plain folder | Edits save to the folder only ("Saves to folder only"); no history, no push. LaTeX: the same. |
| PR-05 | Recent projects | Welcome screen | The last ten projects, newest first; clicking reopens. LaTeX: the same. |
| PR-06 | Open from the command line | `typstuff path/to/project` | Opens that project directly. LaTeX: the same. |
| PR-07 | Clone a repository | File → Clone repository…, Welcome | Clones with git (your credentials) into the chosen folder and opens it. LaTeX: the same. |
| PR-08 | Files panel | Rail → Files | A tree: folders (collapsible, chevron) before files, each by name; text files open on click, others dimmed; the main file marked. LaTeX: the same. |
| PR-09 | New file | File → New file | Creates a text file at a path (subfolders allowed), opens it. A name without an extension gets the document's (`.tex` in a LaTeX project); beside the name a choice of `.typ` or `.tex` (in a build with LaTeX's engine) |
| PR-21 | New folder | Files panel's folder button, a folder's row button or its right-click menu | Made on disk inside the project (or that folder) and shown, though empty (git keeps no empty folders). LaTeX: the same. |
| PR-22 | New file in a folder | A folder's row button (on hover) or right-click → New file here | The file is made inside that folder, which opens to show it. LaTeX: the same. |
| PR-10 | Delete a file | Files panel → file menu → Delete | Removes the file from the project (and the session). LaTeX: the same. |
| PR-11 | Main file | Files panel → file menu → Compile this file | That file is compiled; the choice is remembered per project folder and restored on reopening. LaTeX: a `.tex` file with `\documentclass` can be main; a main file of the other language changes the engine |
| PR-23 | Compile the file at hand | Ctrl+Enter from a Typst file the compiled document does not use (not main, not included, imported or read) | That file becomes the compiled one, with a notice; the pages show it and the cursor on them. LaTeX: from a `.tex` file with `\documentclass` that the document does not use |
| PR-24 | Git submodules | A project folder with a submodule (a shared template at `common/`) | Its files compile, show in the tree (marked "submodule") and are edited and shared live like the others; unchanged, they are nobody's edits. Save and push commits their changes in the submodule's own repository (one commit per author) and pushes it, then moves the project's pointer (gitlink); the project's own commits never hold the submodule's files. A submodule that moved on its remote stops the push with a message. When the submodule's origin is a working folder with the branch checked out (as the meditation books' `common`), git will not move it: the commit stays in the project's copy, and the save popover says so (pull it there to bring it over). Cloning (and joining) fetches submodules, relative URLs too; one not checked out is reported, and such a peer is kept out of sessions with those that have it. LaTeX: the same (a shared `.sty` or `.bib` in the submodule) |
| PR-25 | Back where you left off | Close a project (or open another), reopen it | The same file opens with the cursor where it was, the pages scroll there once compiled, and the side that was active (source or pages) is active again; kept per project in the data folder. A file of the same name in the other project (both have `main.typ`) is read anew each time, so an edit never lands on the other project's text. LaTeX: the same. |
| PR-26 | Close project | File → Close project (by Quit) | Saved (and pushed first, as on quitting, if settings say so), its place kept, the session left; back to the welcome screen. When it would leave edits uncommitted (not pushing on quitting, or conflicts or a failed push in the way) it asks first. LaTeX: the same. |
| PR-27 | Refresh the files | Files panel's refresh button | The folder is read again: files other programs added (an exported PDF, a picture, a `.typ`) join the project, those removed leave it (a text changed in typstuff since stays, and saving writes it back), changed texts are merged in; "No changes in the folder" when it found nothing. LaTeX: the same, a `.tex` or `.sty` too |
| PR-29 | Refresh on coming back | Switch to another program and back | The folder is read again, as by the refresh button, a moment after the window is active again (not again within five seconds). LaTeX: the same. |
| PR-30 | Files not part of the project | A file in the folder that is not text and not in the commit opened (an exported PDF) | Listed greyer in Files, "not part of the project", with a tip: it is neither shared in a session nor committed. LaTeX: the same. |
| PR-31 | Recent projects up to date | Close a project | The welcome's cards are read again: "last commit" is the project's latest, not the one it opened at. LaTeX: the same. |
| PR-28 | The main file's dot | Hover the dot by a file in Files | A tip: the main file is the one compiled into the pages, and another `.typ` file's right-click menu can make it the one compiled. LaTeX: the same, for another `.tex` file with `\documentclass` |
| PR-12 | Default main file | Open a project for the first time | `main.typ` if present, else a sensible first file. LaTeX: a project with no Typst file takes `main.tex`, else the first `.tex` with a `\documentclass` (a package, class or chapter never); compiling it says this build cannot compile LaTeX yet |
| PR-13 | Edits reach the disk | Type, wait for autosave | The files in the folder are rewritten with the session's text. LaTeX: the same. |
| PR-14 | Changes by other programs | Edit a project file in another editor while open | The change is merged into the session as your edit. LaTeX: the same. |
| PR-15 | Binary files | Images, fonts, PDFs in the folder | Available to Typst; not editable as text. LaTeX: available to LaTeX (`\includegraphics`'s images and PDFs, XeLaTeX's fonts) |
| PR-16 | Size limits | Very large or non-UTF-8 text files | Text over 4 MB or not UTF-8 is treated as binary. LaTeX: the same. |
| PR-17 | Hidden files | `.git` and dot-folders | Never read into the project. LaTeX: the same. |
| PR-18 | Import an image | Toolbar → figure, pick an image anywhere | Copied into `images/` and inserted as a figure. LaTeX: `\includegraphics` in a `figure` with an empty `\caption`, graphicx loaded where it is not |
| PR-19 | Export PDF | Ctrl+E, File → Export PDF… | Writes the compiled document as PDF; the dialog starts in the project's folder, at the file last exported to, else named after the main file (main.pdf); "Exported name.pdf (31 pages)" said under the source, with Open and Show in folder. LaTeX: the build's own PDF |
| PR-20 | Quit | File → Quit | Saves; pushes first if set (see ST-08). LaTeX: the same. |

## 2. Source editor

| ID | Feature | How | Expected |
|---|---|---|---|
| ED-01 | Typing and editing | Type in the source | Ordinary text editing; changes compile and show on the pages. LaTeX: the same. |
| ED-02 | Line numbers | Gutter | Shown; the current line highlighted. LaTeX: the same. |
| ED-03 | Wrap long lines | Settings → Editor → Long lines | Wraps to the editor's width, or not. LaTeX: the same. |
| ED-33 | Scrolling speed | Settings → Editor → Scrolling speed | The source scrolls 4 lines a notch of the wheel, and a touchpad's movement as it is, times the speed chosen (50%–600%; any value from 25% to 1000% in settings.json). A wheel counts by its notches even where it also reports pixels (Wayland). LaTeX: the same. |
| ED-34 | Smooth scrolling | Settings → Editor → Smooth scrolling (off by default) | A notch of the wheel glides to its place in a short animation instead of jumping; quick notches add up to where the glide is going; a touchpad scrolls as it moves either way. LaTeX: the same. |
| ED-04 | Undo / redo | Ctrl+Z, Ctrl+Shift+Z, Edit menu | Qt's undo (note: also undoes peers' changes). LaTeX: the same. |
| ED-05 | Cut, copy, paste, select all | Shortcuts, Edit menu, right-click menu | Work on the selection; paste inserts plain text. LaTeX: the same. |
| ED-06 | Right-click menu | Right-click in the source | Cut, Copy, Paste, Select all. LaTeX: the same. |
| ED-07 | Enter in a list | Enter at the end of a list item | New item with the same marker; Enter on an empty item ends the list; a marker typed anyway right after ("- ", "= ") replaces the one put there. LaTeX: in a list, Enter on a `\item` line makes a new `\item` (a description's term left to write); on an empty one the list ends, the cursor going past its `\end`; Shift+Enter types `\\` |
| ED-08 | Shift+Enter | In markup | Inserts a line break (`\`). LaTeX: inserts `\\` |
| ED-09 | Ctrl+Up / Ctrl+Down | Source side | Move by paragraphs (Shift selects). LaTeX: the same (paragraphs part at blank lines) |
| ED-10 | PgUp / PgDown | Source side | Cursor and view move a screen; Shift selects. LaTeX: the same. |
| ED-11 | Wheel scrolling | Wheel over the source | 4 lines per notch; touchpads by their movement. LaTeX: the same. |
| ED-12 | Font size zoom | Ctrl+wheel over the source, Ctrl+plus/minus/0 with the source active | Font size 9–32, remembered; partial wheel steps add up. LaTeX: the same. |
| ED-13 | Double / triple click | In the source | Selects a word / a line. LaTeX: the same. |
| ED-14 | Esc | With a selection | Clears it. LaTeX: the same. |
| ED-15 | Long documents | A 300 KB file | Typing stays immediate (only the visible text is redrawn). LaTeX: the same. |
| ED-16 | Blinking cursor | — | Blinks only while the source is the active side. LaTeX: the same. |
| ED-17 | My name by the cursor | Switching sides, with others in the session | Shown for 2 seconds by the cursor (not when alone: it would only cover the text). LaTeX: the same. |
| ED-18 | Switch between recent files | Ctrl+Tab, Ctrl+Shift+Tab | A list of the files last open in the editor, current first, the previous one chosen; Ctrl+Tab goes down, Ctrl+Shift+Tab up, letting go of Ctrl opens the chosen file, Esc keeps the current one. LaTeX: the same. |
| ED-19 | Each file keeps its place | Go back to a file | Its cursor and scroll are as they were left (while the project is open); a file not visited yet opens at its top. LaTeX: the same. |
| ED-20 | Go to definition | F12, or Ctrl+click on what Ctrl-hover underlines | Your functions and variables (in any project file), imported names, labels from `@references`, the files of `#include` and `#import`; the line flashes and a note says where you came from; Typst's own functions say so (their parameters show in their parentheses); Ctrl+click elsewhere still switches to the pages. LaTeX: commands (`\newcommand`, `\def`, `\DeclareMathOperator`, `\let`), environments (`\newenvironment`, `\newtheorem`), labels from `\ref` and its kin, .bib entries from `\cite` and its kin, and the files of `\input`, `\include`, `\subfile`, `\includegraphics`, `\addbibresource`, `\bibliography`; read from the syntax tree, so without LaTeX's engine too |
| ED-21 | Back and forward | Alt+Left / Alt+Right, the arrows by the file's name | Through the places jumps went (files, search results, definitions, references), as in a browser; holding Alt shows them, the arrows step, letting go of Alt goes there. LaTeX: the same. |
| ED-22 | A label's references | Cursor on a `<label>` or an `@reference` | A strip lists the label and every reference to it in the project (its own file first); F8 / Shift+F8 or a click go through them. LaTeX: on a `\label{…}` or a `\ref{…}` (`\cref{a,b}`: the key the cursor is on) |
| ED-23 | Move lines and paragraphs | Alt+Up / Alt+Down | In the source the cursor's line (or the selected lines) passes the line above or below; a whole paragraph passes the next paragraph, the blank line kept between. On the pages the cursor's paragraph or list item moves. One step to undo. In a list revealed by `#pause` lines a list item passes the `#pause` lines to trade places with the next item, the pauses staying (each step still shows one more item); on the pages and by a drag too (PG-18). On a heading's line, its whole section moves (ED-31). LaTeX: the same; a paragraph passes a whole `\begin…\end` environment |
| ED-24 | Closing brackets | Type `(` `[` `{` `"` `$` in the source; Settings → Editor → Brackets | The closer is typed too, the cursor between; typing the closer right before it steps over it; Backspace right after the opener takes both; a selection goes between them; on the pages, Backspace right after a `]` (which shows nothing there) takes what shows before it inside the brackets, never the `]` alone, and right inside an empty `[]` takes both; not before a word, nor (quotes and `$`) after a word, an escape or an open one on the line. Typed a key at a time, `$[0, 1]$` comes out as typed (in prose, before a block's `]`, after math on the line, before a word, on the pages). LaTeX (`.tex`, `.sty`, `.cls`): the pairs are `{` `[` `$`, and `\(` `\)` and `\[` `\]` (typed after a backslash, not after `\\`; Backspace between them takes both) |
| ED-25 | Insert an article's parts | Insert menu (top bar, and Insert ▾ in the toolbar), palette's Insert section | Theorem, Lemma, Corollary, Definition, Proof, Numbered equation with a label (`eq-1`, `eq-2`, … not yet used); the project's own `theorem`, `proof`, … functions when it defines or imports them, called with their parameters (those before the statement get brackets of their own; a lemma by the project's `theorem` when that has a `kind:`-like parameter), else a numbered figure of that kind (a reference reads "Lemma 1", the outline says "Lemma") and a proof ending in a square, needing no package; the statement's place is the cursor (no `__`), and a label (`<lem:1>`, `<thm:1>`, …: Tab selects its number to name it) follows what can be referred to (not a project function that makes a block); equations numbered by a set rule kept to the one when the project numbers none; a selection goes inside. In a deck (a slide in the outline) the menu lists the new slides and the speaker note first, after a line the numbered equation, citations and references (no theorems nor proof); an article's lists only its parts. The menu's items are always there and act at the editor's cursor (its order changes only while it is shut). After a numbered equation, Tab selects its label to rename it. A block insert (theorem, proof, definition, table, figure, new slide) never splits a heading or a paragraph: on an empty line it goes at the cursor, a selection becomes its content, and on a line with text it goes after the cursor's paragraph (on a heading's line, after the heading), with a blank line around it; a line that opens or closes a block over several lines keeps it at the cursor. A numbered equation, often part of a sentence, goes at the cursor (at the end of a word the cursor is in, a space on a side a word would touch); on a heading's line or an empty one, as a block. LaTeX: `\begin{lemma}\label{lem:1}` … `\end{lemma}` (the statement first, then Tab to the label's number), with `\newtheorem{lemma}{Lemma}` added before `\begin{document}` where the project does not define it; amsthm's `proof` (amsthm loaded where it is not); `\begin{equation}` with `\label{eq:N}` |
| ED-26 | Insert a citation or reference | Insert → Citation, Reference to a label | `#cite(<` with the bibliography's keys to complete (choosing one closes it); `@` with the labels and keys. LaTeX: `\cite{}` and `\ref{}`, tied to the word before (`see~\cite{…}`), the keys or labels offered |
| ED-27 | New bibliography entry | Insert → New bibliography entry… | Type, author, title, year, and as its type has them journal, booktitle ("In"), publisher, pages; the key suggested from the first author's surname and the year (until one is typed); written as BibTeX at the end of the .bib file `#bibliography` reads (else one named in the form, made if new, and `#bibliography(...)` added at the end of the main file), then `@key` where the cursor was (inside a footnote's brackets too), a space before it after a word and after it before one; not in math, code or raw text (the toast says it was added, not cited, and why); the toast's Undo takes back the citation, the entry and a `#bibliography` added; no author and no key, a key in use or not a key, a file that is not .bib: the field marked red, why under it; the author has the keyboard from the start; the empty key field shows the key it will use. LaTeX: `\cite{key}`; with no bibliography yet, `\bibliographystyle{plain}` and `\bibliography{…}` before `\end{document}` (with biblatex, `\addbibresource{…}` in the preamble and `\printbibliography`) |
| ED-28 | Speaker note | Insert → Speaker note | `// NOTE: ` on a line of its own: in a slide at the end of its body (before its closing `]`, indented as its last line), elsewhere the cursor's line when empty, else the next; the dock's slide row shows a notes button on a slide that has some, which goes to its `// NOTE:` line in the source. LaTeX: in a beamer frame `\note{}`, elsewhere `% NOTE: ` |
| ED-29 | Spell checking | Type prose; Settings → Editor → Spelling | Misspelt words of the prose (not code, math, raw text, labels, references, links, comments) get a wavy line in the source and on the pages, a moment after typing; the dictionary is the language's of `#set text(lang: …)` (with `region:`, or as `"en-gb"`; the file's, else the main file's) when Hunspell has it (beside the app, in the data folder's `hunspell`, `~/.local/share/hunspell`, the system's), else en_US, and then a toast says so once ("No en-GB dictionary is installed: spelling uses en-US"), as Settings → Spelling does. Right-click one, in the source or on the pages: corrections, and "Add to the dictionary" (kept in the data folder's `words.txt`). Off without Hunspell or a dictionary. A possessive (`rectangle's`) of a word the dictionary has is not marked, though Hunspell's en_US lists few. The wavy lines (as every mark over the source: find matches, the bracket pair, errors, others' cursors) follow the text when its lines wrap anew, as when a wider side panel opens. F7 and Shift+F7 (Edit → Next / Previous misspelt word, from the source or the pages) select the next or the previous misspelt word, round the text's ends; with none, a toast says so. LaTeX: the prose is the text outside commands' names, math, verbatim, comments, optional arguments and the arguments that name rather than write (`\label`, `\ref`, `\cite`, `\usepackage`, files, lengths, colours); the dictionary is polyglossia's `\setdefaultlanguage`, else babel's main language, else the class's options' |
| ED-30 | Tab through an insert | Tab after an insert (Insert menu, palette, the table grid) | To its next place: a project's theorem's statement (`#theorem[…]`: a parameter with a default, as `name:`, is left out), then after it; a proof's statement then after it; an equation's label; a table's cells row by row then after it. With none left, Tab is a tab. LaTeX: the same for LaTeX's inserts (a theorem's, an equation's label, a figure's caption, a new frame's places) |
| ED-31 | Move a section | Alt+Up / Alt+Down with the cursor on a heading's line (source or pages); the outline (NV-20) | The whole section moves (the heading to the line before the next heading of its level or higher, its subsections with it) past the neighbouring section of the same level, the blank lines between sections kept; never out of its parent section (next to a heading of a higher level nothing moves). One step to undo. A heading inside a slide's block (`#slide[ = T … ]`) keeps the line rules. LaTeX: `\part` … `\subparagraph` (starred too) starting a line; none in verbatim environments; a section never moves past `\end{document}`, `\appendix` or the bibliography |
| ED-32 | Comment lines | Ctrl+/ in the source; Edit → Comment or uncomment lines | The cursor's line, or the selected lines, commented out with `// ` at their least indentation (blank lines left alone), or uncommented when every line with text is commented already. The cursor stays on its text; a selection grows to the lines changed. One step to undo. LaTeX files take `% ` |

## 3. Syntax colouring and completion

| ID | Feature | How | Expected |
|---|---|---|---|
| SY-01 | Typst colouring | Open a `.typ` file | Headings, strong, emphasis, links, labels, references, raw, keywords, functions, strings, numbers, math, comments, escapes, errors coloured (Typst's own parser).. LaTeX (`.tex`, `.sty`, `.cls`): commands, `\begin`/`\end` and the preamble's set-up commands (as keywords), section titles (as headings), `\textbf`/`\emph`, labels, references and citations, `\url`/`\href`, verbatim and `\verb` (as raw), math delimiters and operators, comments, escapes, `#1`; an unclosed brace, math or environment in red (typstuff's LaTeX syntax tree) |
| SY-02 | Colours follow edits | Type | Edited lines recoloured at once; the whole file re-read in the background shortly after. LaTeX: the same, from the LaTeX syntax tree |
| SY-03 | Colours after opening | Open a project or switch files | Text always coloured (regression: sometimes stayed plain). LaTeX: the same. |
| SY-04 | Completion | Ctrl+Space (outside a call's parentheses, where it shows the parameter card, SY-07, unless in a string there), or typing `#` | A list of completions (functions, variables, labels, fonts…) from Typst, alphabetical, each described in a line; typing narrows it (those starting with it first, then those containing it, then those with its letters in order: "ntsm" finds Noto Sans Mono), a name while it is a name and a string (a font, a path) up to its quote; anything else or moving away closes it; a font shows a line set in it; arrows, Enter or Tab to apply, Esc to close. LaTeX: `\` opens the commands (the catalog's and those the project defines; math's only in math), `\begin{` the environments (choosing one writes its body and `\end`), `{` and `,` an argument's labels, keys or files; nothing in comments or verbatim text; read from the syntax tree, so without LaTeX's engine too |
| SY-05 | Completion placeholders | Apply a snippet completion | Cursor goes to the first placeholder. LaTeX: `\frac{numerator}{denominator}` and the like |
| SY-06 | Label completion | `@` (toolbar reference button) | Lists the project's labels. LaTeX: Insert → Reference to a label writes `\ref{}` and lists them |
| SY-08 | What a reference reads | `@` completions | Each label also says what a reference to it reads ("Equation 15", "Table 1"; nothing when the element is not numbered), from the latest compile; a .bib key says its authors and year ("Knuth 1968", "Doyle and Snell 1984", "Levin et al. 2009"; "Citation" when the entry has neither) and its title. LaTeX: what the label marks and its text ("Figure", "Section", a caption or title), read from the source, without the number (that awaits phase 11's resolved values) |
| SY-09 | Speaker notes coloured | `// NOTE: …` comments | Drawn in amber on a pale amber ground, apart from other comments. Beamer: not coloured apart (a `\note{…}` is ordinary code) |
| SY-07 | Parameter card | Ctrl+Space in a call's parentheses (Typst's own functions), source side; Ctrl+Space again, Esc, or leaving every call puts it away | Under the cursor: the parameter it is on (positional or named, required or its default, the types and values it takes, what it does from Typst's docs), or the function's summary between arguments; every parameter's name below, those in the call green; hovering a name shows it; it follows the cursor from call to call; hidden while completions are open. LaTeX: none (Ctrl+Space completes); the call inspector on the pages edits the catalog's commands (WG-01) |
| SY-10 | Parameter card beside the code | Ctrl+Space in a call's parentheses | To the right of the line when the lines it lies beside leave room (narrower, down to 300 px, if need be), so that it covers no code; else under the line (above it at the foot of the view). LaTeX: none (SY-07) |
| SY-11 | `@` asks for references | Type `@` at a word's start in markup | The completions of labels and the bibliography's keys open, narrowed as you type (`eq:` too); not in math, code, strings or raw text, nor after a letter (`a@b`) or a backslash. LaTeX: in `\ref{…}`, `\cite{…}` and their kin, after `{` or `,` |

## 4. Compiling and the preview

| ID | Feature | How | Expected |
|---|---|---|---|
| CP-01 | Live compile | Type | The main file recompiles on every change, in the background. LaTeX (with LaTeX's engine): PhiTeX builds each change as an edit of the last build (a word in about 10–250 ms); pdfLaTeX, or XeLaTeX where the main file says `% !TEX program = xelatex`; LuaLaTeX is said not to be supported yet |
| CP-02 | Status | Status strip | "Compiled in N ms", or the error count (a bracket left open counts once: what follows it in its file is not counted); LaTeX: while a build of the whole document runs (the first, or after the preamble changed), "Building the whole document (its first build, or the preamble changed): this takes a few seconds" |
| CP-03 | Errors keep the pages | Introduce an error | The last good pages stay (no flash to empty). LaTeX: the same. |
| CP-04 | No pages yet | Broken first compile | The page shows with the error as code (CP-15); the preview explains only when even that does not compile. LaTeX: no error marked as code; the error and the pages kept as they were (CP-03), else the explanation |
| CP-05 | Only changed pages redrawn | Edit page 40 of 91 | Only that page re-rendered; no flicker. LaTeX: the same (PhiTeX's page hashes) |
| CP-06 | Visible pages first | Open a long document | Pages in view render before others. LaTeX: the same. |
| CP-07 | Preview zoom | Ctrl+wheel over the pages, the zoom bar (− 100% +), Ctrl+plus/minus/0 with the pages active | 25%–400%; sharp after re-render. LaTeX: the same. |
| CP-08 | Page wheel scrolling | Wheel over the pages | 120 px per notch; touchpads by their movement, sideways when wider than the view. LaTeX: the same. |
| CP-09 | Fast recompiles | Edit a large document | Each compile starts from the last one's positions (usually one layout pass). LaTeX: PhiTeX's live session builds from the edited paragraph on, the pages before it kept; a preamble edit builds everything again (said in the status) |
| CP-10 | Fonts | Settings → Packages and fonts | Typst's own fonts always; system fonts if allowed (next start). LaTeX: TeX Live's fonts; XeLaTeX's `fontspec` finds the system's |
| CP-11 | Packages | `#import "@preview/…"` | Downloaded once into the cache if allowed. LaTeX: `\usepackage` from TeX Live, else from Shelf where allowed (Settings → LaTeX) |
| CP-12 | Bibliographies | `#bibliography("refs.bib")` | Compiles with the project's .bib. LaTeX: `\bibliography` with BibTeX and biblatex's `\addbibresource` with biber, run by PhiTeX as latexmk would |
| CP-13 | Include other files | `#include "notes.typ"` | Compiled, and their positions map to that file. LaTeX: `\input`, `\include` and `\subfile`, their positions mapped to their files |
| CP-14 | Errors in the source | A compile error or warning | A red (amber) mark behind the line number, a wavy line under it (to its line's end for one that runs on); a card with Typst's message and hints, and typstuff's for common slips (a `<` or `@` meant as text), while the cursor is on it or the mouse over its line or mark; the card goes over the line instead when the view has no room for it under (the last lines), never past the editor's edge. LaTeX: TeX's errors at their place in the source (its help and context as hints); its warnings (undefined references, overfull boxes) come a moment after the typing pauses. LaTeX: TeX's overfull, underfull, tight and loose boxes are counted, not listed ("No errors (3 box warnings hidden)"); the problems list says how many with Show / Hide, as Settings → LaTeX does |
| CP-15 | Errors on the pages | Type so that the document does not compile | The pages still show the text as it is now: each error's text set as marked code (a tinted box, in a monospace font, nothing in it read as markup or code; a call or equation with an error in it whole), the rest laid out as usual; the cursor, clicks and typing work in the marked code too; the project's text is never changed. A wavy line under each error; while the cursor rests in one (not while typing), the error in the dock under the pages (PD-06), and its card while the mouse is over it. The status says "Errors shown as code on the pages"; PDF export refuses until they are fixed. When even that does not compile, the last good pages stay, with what was typed since drawn where it goes. LaTeX: each error is placed on the pages at the first glyph of its place, or the next one (the pages are those of the build with the error: TeX goes on past it) |
| CP-16 | Fit width, fit page | A click on the zoom bar's percentage: Actual size, Fit width, Fit page | Fit width: the page as wide as the view (100% with continuous pages); Fit page: all of the page in view. While the pages are wider than the view, the sideways scroll bar stays shown. LaTeX: the same. |
| CP-17 | Pages behind an error | An error that even marked code cannot compile | A small "Not up to date" badge at the top right of the pages while they are the last good compile's (none while the errors show as code). LaTeX: the same. |
| CP-18 | The first error, and F8 | Errors or warnings in the compile | The status bar names the first error after the count ("Unknown variable: nope (main.typ:7)"), a click going to it; F8 and Shift+F8 go to the next and the previous error or warning (by file, then place; round the ends), except while a label's references are listed under the cursor, which F8 steps through. A problem inside a package's file is placed at the project's call that led to it (its hint names the package's file); one with no such call (a template's font warning) reads "(in @preview/…)", and a click on it lists the problems: no click, F8 or definition opens a package's file, and the editor takes no typing in a file the project has no text for. LaTeX: the same, TeX's messages ("Undefined control sequence") |
| CP-19 | A stray `$` marked where it is | An unclosed `$` that took the next formula's `$` as its closer | The error is marked at the stray `$` (the last `$` of the first paragraph before the reported one with an odd number of them; escapes, raw text and comments left out), its hint saying the line where Typst found a `$` unclosed. LaTeX: TeX's "Missing $ inserted" is marked at the `$` left open before it, saying to close it or type `\$` |
| CP-20 | Font warnings say what to do | `unknown font family: …` | The card's and the Problems list's hint: install the font (and restart) or choose another in Document style. LaTeX: fontspec's missing font says to install it or name another in `\setmainfont`; TeX's commonest errors (an undefined command or environment, a missing `$`, a runaway argument, a missing file) say what they usually mean |
| CP-21 | Quiet about lost pages | A deck loses pages | A page no longer in the document draws nothing and logs nothing; the picture shown stays until its page goes. LaTeX: the same (beamer decks too) |

## 5. The shared cursor and the active side

| ID | Feature | How | Expected |
|---|---|---|---|
| CU-01 | One cursor, two sides | — | Source and pages share a cursor; one side is active (blinks, takes typing). LaTeX: the same (phase 5's shared cursor, from PhiTeX's glyph origins) |
| CU-02 | Cursor on the pages | Move the cursor in the source | Drawn at the right place on the pages, faded while the source is active. LaTeX: placed from PhiTeX's glyph origins (a glyph's height estimated from its font size); inside a ligature, a share of its width |
| CU-03 | Code positions | Cursor in code that draws nothing | Faded caret at the nearest text. LaTeX: a command, an argument that shows nothing or an empty line: faded at the text that comes next in its paragraph, else after the text before it (a command ending a paragraph) |
| CU-04 | Trailing space | Type a space after a word | The page caret moves a space on. LaTeX: the same (phase 5's shared cursor, from PhiTeX's glyph origins) |
| CU-05 | Switch sides | Ctrl+Enter, the button beside Share, Ctrl+click | Switches; with others in the session, my name shown 2 s on both sides. LaTeX: the same (phase 5's shared cursor, from PhiTeX's glyph origins) |
| CU-06 | Click on the pages | Click text on a page | Cursor goes there in the source; pages become active; neither view jumps (the source scrolls only if the cursor is out of view). LaTeX: what a macro made (a section's number, a running head) goes to its call |
| CU-07 | Ctrl+click on the pages | Ctrl+click | Cursor goes there, the source becomes active (my name tag shown with others in the session). LaTeX: the same (phase 5's shared cursor, from PhiTeX's glyph origins) |
| CU-08 | Reveal the cursor | Ctrl+Enter / View → Switch sides | Pages scroll to it (unless in view) and a ring pulses. LaTeX: the same (phase 5's shared cursor, from PhiTeX's glyph origins) |
| CU-09 | Pages follow the cursor | Page side: arrows, typing, PgDown past the view's edge | Pages scroll just enough to keep it in view. LaTeX: the same (phase 5's shared cursor, from PhiTeX's glyph origins) |
| CU-10 | Selections on the pages | Select in the source | Drawn on the pages like an editor's selection. LaTeX: the same (phase 5's shared cursor, from PhiTeX's glyph origins) |
| CU-11 | Math carets | Cursor in a complex equation | Carets at sensible glyph edges, tall for big operators. LaTeX: at the glyph edges, each caret as tall as its glyph's font size (a big operator's is not taller yet) |
| CU-12 | Stale pages | Latest compile failed | My page caret hides where the pages are out of date. LaTeX: a build that stops with no pages (a missing file) leaves the last pages, what was typed since drawn where it goes and my caret where it was in what they show |
| CU-13 | Typing ahead of the compile | Type, at the end of a paragraph or anywhere | Until the pages show the new text, each caret stays where it was in the text they show (the end of what was there), never jumping to another line for a moment. LaTeX: the same (phase 5's shared cursor, from PhiTeX's glyph origins) |

## 6. Editing on the pages

| ID | Feature | How | Expected |
|---|---|---|---|
| PG-01 | Typing on the pages | Page side, type | Edits the source at the cursor. LaTeX too |
| PG-02 | Left / Right | Page side | Step to where the cursor visibly moves, passing over code (a link's `#link(…)[`) to the next text; stop on entering an equation; into an empty footnote (at the foot of the page, its card open) and out of a note back to its marker in the line. LaTeX: the same, passing over commands (`\textbf{`, `\href{…}{`) |
| PG-03 | Up / Down | Page side | A line of the pages up/down as they show it, keeping the column; an equation counts as one line; through tables across pages (repeated headers too); into and out of included files (opening that file), but a Shift selection stops at a file's edge; down the main text only, passing over running headers and footers, page numbers, the outline and a template's own text (a "Chapter 2" label); a heading's caret is on its own page, not in the outline. LaTeX: the same. |
| PG-04 | Home / End | Page side | Ends of the page line (past math at a line's end, as a proof's box, not into it; before what a function from another file draws there; End at a link's text's end goes past the link; from inside inline math too). LaTeX: the same. |
| PG-05 | Ctrl+Up / Ctrl+Down | Page side | By paragraphs. LaTeX: the same. |
| PG-06 | PgUp / PgDown | Page side | A screen of the pages; cursor to the text at the same place in view. LaTeX: the same. |
| PG-07 | Shift + any move | Page side | Extends the selection. LaTeX: the same. |
| PG-08 | Mouse selection | Drag, Shift+click | Selects on the pages, mirrored in the source. LaTeX: the same. |
| PG-09 | Double / triple click | On the pages | Word / line, dragging on by words or lines. LaTeX: the same. |
| PG-10 | Right-click menu | On the pages | On a misspelt word, its corrections and "Add to the dictionary" first (as in the source); Cut, Copy, Paste, Select all, AI assistant, then Show in source, Move item up / down (as Alt+Up / Alt+Down, greyed where it cannot move) and, in a slide, Duplicate slide and Delete slide (cursor moves there first if outside the selection: onto the copy clicked of text shown on several pages, the place read before the keyboard comes back from a field, so the pages do not move). LaTeX: the same. |
| PG-11 | Copy and paste | Page side | Uses the source text. LaTeX: the same. |
| PG-12 | Enter | Page side | New paragraph, or new list item; the caret goes to the start of the new line though nothing is drawn there yet. LaTeX: a new paragraph, a new `\item` in a list, and in a table (`tabular` and its kin) the row ends with ` \\` |
| PG-13 | Shift+Enter | Page side | Line break; the caret goes to the next line's start. LaTeX: `\\` |
| PG-16 | Backspace over a whitespace run | Page side, in markup, after two or more spaces/newlines (shown as one space or one paragraph break) | The whole run goes in one keystroke. LaTeX: `---` and `--` go whole too; Typst's `[]` and list markers are left to the usual Backspace |
| PG-14 | Esc | Page side | Clears the selection. LaTeX: the same. |
| PG-15 | Drag across files | Drag from one file's text into another's | Selects nothing. LaTeX: the same. |
| PG-17 | Select a sentence | Alt+click on the pages (Ctrl+click goes to the source) | The sentence there (to its . ! or ?, within its paragraph or list item, without the item's marker); dragging on extends by sentences. Help → Mouse on the pages lists the clicks. LaTeX: a paragraph, an `\item` (without it), a heading or an environment's `\begin`/`\end` line bound a sentence |
| PG-18 | Drag a paragraph | The handle in the pages' left margin beside the paragraph or list item under the mouse | A line shows where it goes; dropped on another block, it goes after it (down) or before it (up), by Alt+Up / Alt+Down's steps (never out of its slide), one step to undo; the handle stays inside the page, clear of the steps' marks just outside its edge (SL-06). LaTeX too: a heading's line stands alone, and a paragraph never leaves its environment |
| PG-20 | Clicking a drawing | A click on text drawn by a function defined in another file (a cetz drawing's labels made in `figures.typ`) | The cursor stays in the file being edited, in the call that draws it (found between this file's text above and below the click); the dock offers "Go to the definition in figures.typ" while the cursor stays there. Text of an included file still opens that file, and Ctrl+click still goes where Typst says. LaTeX: a click on a figure's image (above the text nearest it, its caption) goes to the figure's `\includegraphics` or `tikzpicture` |

## 7. Math lens

| ID | Feature | How | Expected |
|---|---|---|---|
| ML-01 | Opens in equations | Page side, a click on `$…$` or Enter with the cursor in it (the arrows into it leave it shut, and the next arrow passes it whole) | The dock under the pages shows the equation's source, with the cursor; the equation is outlined on the page. LaTeX: `$…$`, `\(…\)`, `$$…$$`, `\[…\]` and the math environments (`equation`, `align` …), from the syntax tree of the text as built |
| ML-02 | The page stays | Display equation | Nothing moves on the page: the lens is in the dock, not between the lines. LaTeX: the same, for `$…$`, `\(…\)`, `\[…\]` and the math environments |
| ML-03 | Inline math | Inline equation | The same, in the dock. LaTeX: the same, for `$…$`, `\(…\)`, `\[…\]` and the math environments |
| ML-04 | Typing in the lens | Type | Edits the equation in one step (no half-compiled states). LaTeX: the same, for `$…$`, `\(…\)`, `\[…\]` and the math environments |
| ML-05 | Leaving | Arrows past its ends (Ctrl+Left and Ctrl+Right too), Up/Down past first/last line, Esc, Ctrl+Enter | To the equation's edge, the page line above/below, after the equation, or the source. LaTeX: the same, for `$…$`, `\(…\)`, `\[…\]` and the math environments |
| ML-06 | Shift in the lens | Shift+arrows | Selection carried out of the lens. LaTeX: the same, for `$…$`, `\(…\)`, `\[…\]` and the math environments |
| ML-07 | Errors | Error inside the equation | Shown in the lens footer; the equation faded on the page. LaTeX: the same, TeX's error in the formula |
| ML-08 | Remote edits | Someone edits the equation | Lens shows the new text. LaTeX: the same, for `$…$`, `\(…\)`, `\[…\]` and the math environments |
| ML-09 | The dollars stay | Lens open | It edits what is between the `$`s; emptied, `$$` stays; Backspace in the empty field takes the formula away. LaTeX: whatever its delimiters (`\[` and `\]`, `\begin{equation}` and `\end{equation}`); the lens colours as LaTeX; a label is `\label{…}` inside the environment |
| ML-10 | Arrows pass formulas | Page side, Right or Left onto an equation | The cursor stops in it with the lens shut; the next press goes past it; Enter opens the lens. LaTeX: the same, for `$…$`, `\(…\)`, `\[…\]` and the math environments |
| ML-11 | A click opens display math | Click on a display equation, at its right edge too | Its field opens in the dock, as for inline math (its area counts, a little round it); a click well beside it leaves the cursor after it. LaTeX: the same, for `$…$`, `\(…\)`, `\[…\]` and the math environments |
| ML-12 | Enter after display math | Enter at a display equation's end on the pages | The new paragraph goes after its label (`$ … $ <eq:x>`), never between the two. LaTeX: the same; a `\label` is inside its environment, so the paragraph goes after `\end{…}` |
| ML-13 | Pages still after a fixed formula | An error typed in the dock's math field, fixed, the field closed | The pages stay where they were when the cursor was in view (they no longer scroll it to a third of the way down). LaTeX: the same, for `$…$`, `\(…\)`, `\[…\]` and the math environments |

## 8. Link card

| ID | Feature | How | Expected |
|---|---|---|---|
| LK-01 | Opens on links | Page side, cursor inside `#link(…)[…]`, `#link(<label>)[…]` or a bare URL | The link card in the dock: the destination, Open, Remove link. LaTeX: in `\href{…}{…}`, `\url{…}` and `\hyperref[label]{…}` |
| LK-02 | Edit the destination | Click the field, type, Enter | The source's destination changes (quoted for addresses, https:// added to one typed without it, as-is for labels), and the cursor goes on in the link's text (a new link without text shows its address there, selected, for typing its own); Esc restores. LaTeX: written in its braces as typed (`%` and `#` escaped), https:// added to an address without a scheme |
| LK-03 | Open | Open button (addresses only) | Opens in the browser. LaTeX: the same. |
| LK-06 | Go to | Go to button (label links, `#link(<x>)[…]`) | Source and pages go to what the label marks, the cursor at its first text. LaTeX: `\hyperref[label]{…}` goes to the start of the labelled environment, or the heading before its `\label` |
| LK-04 | Remove link | Button (links with text) | Keeps the text, drops the link. LaTeX: `\url{…}` leaves its address as text |
| LK-05 | Typing stays on the page | Card open, type | Edits the link's visible text. LaTeX: the same, the `\href`'s text |
| LK-07 | New link on the pages | Select text on the pages, Ctrl+Shift+K | The card opens with its address field selected; type the address, Enter. LaTeX: `\href{https://}{…}`, hyperref loaded where the preamble lacks it |

## 9. Formatting toolbar and shortcuts

| ID | Feature | How | Expected |
|---|---|---|---|
| FM-01 | Paragraph style | Toolbar dropdown, Ctrl+Alt+0–3 | Body text, Heading 1–3, bullet/numbered list, quote. LaTeX: `\section{…}`, `\subsection{…}`, `\subsubsection{…}`, `itemize`, `enumerate` and `quote`; each again (or body text) takes it off |
| FM-02 | Inline styles | Buttons; Ctrl+B, Ctrl+I, Ctrl+U, Ctrl+Shift+X, Ctrl+Shift+C | Bold, italic, underline, strikethrough, code; markup where it works, function form inside words/across paragraphs. LaTeX: `\textbf`, `\emph`, `\underline`, `\sout` (ulem loaded where it is missing), `\texttt` |
| FM-03 | More styles | Buttons | Highlight, superscript, subscript. LaTeX: `\hl` (soul loaded where it is missing), `\textsuperscript`, `\textsubscript` |
| FM-04 | Toggle off | Button with the style on | Removes the style around the cursor/selection. LaTeX: the same (the command taken off, its text kept) |
| FM-05 | Word at the cursor, or while typing | No selection | Styles the word under the cursor; between words, switches the style on (an empty pair, the cursor in it), and pressed again at the end of what was typed switches it off (the cursor goes past the closing mark). LaTeX: the same (`\textbf{}` with the cursor inside) |
| FM-06 | Lit buttons | Move the cursor | Buttons show the styles in effect. LaTeX: from the commands and environments around the cursor |
| FM-07 | Faded buttons | Cursor in code or math | Buttons that don't apply fade. LaTeX: the same, in math, verbatim, comments and the preamble |
| FM-08 | Lists | Ctrl+Shift+8 / Ctrl+Shift+7, the buttons | Bullet / numbered list on the selected lines (toggle); paragraphs made a list lose the blank lines between them (a tight list), and a list taken off becomes paragraphs again. LaTeX: an `itemize` or `enumerate` of the lines, a list taken off as paragraphs, one kind made the other |
| FM-09 | Math | Ctrl+M, Ctrl+Shift+M | Inline / display math (toggle). LaTeX: `$…$` and `\[ … \]` |
| FM-10 | Link | Ctrl+Shift+K; the link button | The shortcut wraps in `#link("https://")[…]` with the address selected (a selected address links itself); the button opens a popover with Address and Text (the selection), Tab between them, Enter writing `#link("…")[…]` (https:// added; a `<label>` stays one); in a link, the button takes it off. LaTeX: `\href{https://}{…}` and the popover's `\href`/`\url`, hyperref loaded where it is missing |
| FM-11 | Footnote | Ctrl+Alt+F | Wraps in `#footnote[…]`. LaTeX: `\footnote{}` after the selection |
| FM-12 | Reference | @ button | Inserts `@` and offers labels (after a heading's or item's marker at a line's start; spaced from a word before or after it). LaTeX: `\ref{}` tied to the word before with `~`, the labels offered |
| FM-13 | Figure | Image button | Pick an image; copied into the project; then how wide: Small (30%), Medium (60%, Enter) or Full width (Esc: nothing inserted); the figure inserted with `image("…", width: …)`. LaTeX: a `figure` environment with `\includegraphics[width=0.6\linewidth]{…}` and a `\caption{}`, graphicx loaded where it is missing |
| FM-14 | Table | Table button | A size grid (up to 8 × 8, 22-pixel cells, the column numbers along its top and the rows' down its left; the mouse or the arrows pick, a click or Enter inserts; it reads "3 columns × 4 rows") makes an empty table of that size, the cursor in its first cell (Tab: the next cell, ED-30); the grid (as the link popover) on a card of its size under its button. LaTeX: a `tabular`, the cursor in the first cell, Tab to the next |
| FM-15 | Both windows | Separate-windows layout | Both windows' toolbars and shortcuts work. LaTeX: the same. |
| FM-16 | List hint | The list button (or the style menu) first making a list of a paragraph | A note under the button: Enter splits an item, an empty item's Enter ends the list, Tab indents; shown once (kept in the settings). LaTeX: the same for `itemize`'s `\item`s |
| FM-17 | Why a button is greyed | Hover a greyed toolbar button | Its tip says why: "Bold: formatting is for text; the cursor is in code", "…: not available inside math" (in raw text, or a file that is not Typst, likewise). LaTeX: the same, saying where (math, verbatim, the preamble) |

## 10. Layouts, panels and zoom

| ID | Feature | How | Expected |
|---|---|---|---|
| LY-01 | Side by side | View → layout | Source and pages split, resizable divider. LaTeX: the same. |
| LY-02 | One side at a time | View → layout | Only the active side shows; switch with Ctrl+Enter or the button beside Share. LaTeX: the same. |
| LY-03 | Separate windows | View → Pages in a separate window | Pages in their own window with their own toolbar; typing there edits the source; Ctrl+Enter brings the other window forward. LaTeX: the same. |
| LY-04 | Closing the pages window | Close it | Back to side by side. LaTeX: the same. |
| LY-05 | Layout remembered | Restart | Same layout. LaTeX: the same. |
| LY-14 | Next layout | Ctrl+\, palette | Side by side → one side at a time → separate windows → side by side; the View menu shows Ctrl+\ by the next one. LaTeX: the same. |
| LY-06 | Side panels | Rail: Files, Outline, Search, History; Settings at the bottom | Switch panels. LaTeX: the same. |
| LY-07 | Hide the side panel | Click the open panel's tab; View → Hide side panel | Panel hidden, editor wider; any tab brings it back. LaTeX: the same. |
| LY-08 | Zoom the active side | Ctrl+plus/minus/0, View menu | Font size or page zoom, whichever side is active. LaTeX: the same. |
| LY-09 | Window icon | Desktop | typstuff's icon at every size. LaTeX: the same. |
| LY-10 | Menus | File, Edit, View, Insert, Session, Help | Every item works; shortcuts shown; in an open menu Left and Right open the menu beside it (round from Help to File; Right on a submenu's row opens the submenu). LaTeX: the same. |
| LY-11 | Keyboard shortcuts help | Help → Keyboard shortcuts | A list of every key, grouped: the menus' (the mouse's too), the palette's commands, the toolbar's and the text's (it opened the palette before); Edit → Go to line (on the pages: page)… Ctrl+G and Command palette… Ctrl+K; every key listed is bound (a test reads the window's Shortcuts). LaTeX: the same. |
| LY-12 | About | Help → About typstuff | Version and licenses. LaTeX: a build with LaTeX's engine says it is licensed as a whole under the AGPL-3.0 (it includes PhiTeX; typstuff's own files are MIT) and links its source at the commit it was built from |
| LY-13 | Typst documentation | Help menu | Opens the docs in the browser. LaTeX documents: LaTeX documentation (latex-project.org) |
| LY-15 | Single page | View → Continuous pages / Single page | The pages one at a time (for slides), each fitted to the view and centred; PgDn / PgUp on the page side step a page, the cursor with it; the wheel (a page a notch) and the arrows by the page counter show another page and leave the cursor where it is; the cursor going to another page (typing, arrows, search, the outline) shows that page; remembered. LaTeX: the same, for beamer decks |
| LY-16 | Single page centred | One page at a time | A page that fits is centred in the view above the dock's bar; a dock tool, opening, goes over its foot rather than moving it. LaTeX: the same. |
| LY-17 | Page thumbnails | One page at a time; View → Show / Hide page thumbnails | A strip of the pages' thumbnails above the page, the page shown outlined; a click shows that page (the cursor stays); the wheel over it turns pages as over the page (Shift+wheel five), a sideways swipe scrolls it; thumbnails drawn small, only for those in the strip's view; remembered. LaTeX: the same. |
| LY-18 | Go to a page | Ctrl+G on the page side, or a click on the page counter | A field to type the page (in a deck, the slide) to go to; Enter goes there, the cursor on its first text and the source scrolled to it, Esc does not; in continuous pages too (the page at the top of the view). One page at a time, Enter also takes the cursor to the page's (the slide's) first text, as Ctrl+PgDown does, so the outline and the dock follow; the field's hint says what to type ("Slide 1–7"). LaTeX: the same; in a beamer deck, the frame |
| LY-19 | Faster through decks | Shift+wheel, one page at a time | Five pages a notch (sideways wheel events as well), stopping at the ends. LaTeX: the same. |
| LY-20 | Round the window by keyboard | F6, Shift+F6 | The keyboard goes round the rail, the side panel (its first field or list), the source and the pages; in the rail Up and Down go along the buttons, Enter or Space chooses. LaTeX: the same. |
| LY-21 | Menus by keyboard | Alt+F, Alt+E, Alt+V, Alt+I, Alt+S, Alt+H | Opens File, Edit, View, Insert, Session or Help. LaTeX: the same. |
| LY-22 | Focus shown | Tab or F6 to the rail or the toolbar | A ring on the rail button or toolbar button that has the keyboard (a click never gives the toolbar the keyboard). LaTeX: the same. |
| LY-23 | One side panel width | Drag the line between the side panel and the text | Files, Outline, Search, Style and History share one width (180–480 px), kept in the settings; the AI panel is never narrower than 320. LaTeX: the same. |
| LY-24 | Page thumbnails from either mode | View → Show / Hide page thumbnails | In single page it shows or hides the strip; in continuous pages it is not greyed, says "(single page)" and sets it for then. LaTeX: the same. |
| LY-25 | Tips that go | Hover a toolbar button, then open a menu by its key; click a menu item over the outline | A tip goes when a menu or a dialog opens, and a hover that a menu closing gives back (the mouse not moved: on the toolbar button, on an outline row under the item clicked) shows no tip until the mouse leaves and comes back: the tip stayed over the menu bar or the outline while the user typed. LaTeX: the same. |

## 11. Navigation: outline, search, palette, problems

| ID | Feature | How | Expected |
|---|---|---|---|
| NV-01 | Outline | Rail → Outline | Headings (`= …` and `#heading(…)[…]`, with levels), figures (by their caption, else what they are: a theorem made as a figure by its supplement or kind, "Lemma"), labels where they are defined (not where passed to a function, as in `#link(<x>)`); main file first. LaTeX: `\part` … `\subparagraph` (starred too), beamer frames (titled by `\begin{frame}{…}` or `\frametitle`), figures and tables by their caption, `\label`s, through `\input`, `\include` and `\subfile` from the main file, then the `.tex` files nothing brings in; the highest heading the document has is level 1 |
| NV-02 | Outline jump | Click an entry | Source and pages go there. LaTeX: the same (`\section` and its kin, frames) |
| NV-03 | Who is where | Live session | The outline shows who is in which section. LaTeX: the same. |
| NV-04 | Errors by section | Errors | The outline marks the sections with errors. LaTeX: the same, TeX's errors by the section they are in |
| NV-05 | Search | Ctrl+Shift+F, Edit → Search the project, View → Search | Searches all files, the current file's matches first; a one-line selection becomes the query; Enter goes to the first, Esc back. LaTeX: the same. |
| NV-06 | Search jump | Click a result | Source and pages go there. LaTeX: the same. |
| NV-07 | Command palette | Ctrl+K, Edit → Go to… | Headings, labels, files and commands as you type (text visible); arrows, Enter. LaTeX: the same (`\section`s, `\label`s, files) |
| NV-08 | Problems | Click the error count | Errors and warnings with hints; click to jump. LaTeX: the same; box warnings counted apart (CP-14) |
| NV-09 | Line and column | Status strip | "Ln N, Col M". LaTeX: the same. |
| NV-10 | Find in the file | Ctrl+F, Edit → Find | A bar over the source's top right; a one-line selection becomes the query; typing finds the first match after the cursor; "N of M"; Enter / Shift+Enter and F3 / Shift+F3 step, round the ends; the matches marked in the source and on the pages, the current one stronger; Esc (from any of its fields and buttons) closes it, back to the text; a match in text shown on several pages (a slide's title on its steps) is marked on each just over the match. LaTeX: the same. |
| NV-11 | Find options | Aa and ab by the find field (both searches) | Match case; whole word (not inside a longer run of letters, digits and _). LaTeX: the same. |
| NV-12 | Replace in the file | Ctrl+H, Edit → Replace | The keyboard goes to "Replace with" for a selection made the query, else to the query (an earlier one selected); Tab goes from the query to "Replace with" (its old text selected, to type over), then to Replace and All. Unless Match case is on, the replacement takes each match's case (capitalised, in capitals, in lowercase for a lowercase match unless it has capitals past its first letter ("LaTeX"), else as typed). Enter in the replace field (or Replace) replaces the current match and goes on; All replaces every one in one step to undo; undoing it puts the cursor on the first change, not at the top of the file |
| NV-13 | Search counts and snippets | Search panel | Each file's heading says how many matches it has, the headline the total ("15 matches on 13 lines": a line with more is one row, "×2"); each line is cut at words around the match; replacing, "~~old~~ → new". LaTeX: the same. |
| NV-14 | Replace across the project | Search panel → the → toggle | Every match listed with what it becomes (in the match's case unless Match case is on, as NV-12), ticked; untick to leave one; Replace N applies them as edits that go to everyone, each file's undoable there (Ctrl+Z once it is shown); F3 / Shift+F3 step through the project's matches from the text; the toast says which other files' replacements are undone in those files. Turning the toggle on gives the keyboard to "Replace with" (off, back to the query); undone in the file shown, the cursor goes to its first change. LaTeX: the same. |
| NV-15 | Labels say what they mark | Ctrl+K, a label | Beside `<tab:gaps>`, what it marks from the latest compile: "Table 3: Spectral gaps" (its reference and caption or title); typing the caption finds it. LaTeX: from the syntax tree (no numbers): "Section: Intro", "Figure: its caption", "Equation", a theorem's name; shown as `\label{…}` |
| NV-16 | The section in the top bar | Move the cursor | After the file's name, the heading the cursor is under in that file. LaTeX: the same (the `\section` the cursor is under) |
| NV-17 | The pages follow a file change | Files panel, Ctrl+Tab, Back | Going to another file shows its cursor's place on the pages too. LaTeX: the same. |
| NV-18 | Go to a line | Ctrl+G with the source active | A box over the source's top right for the line's number ("1–N"); Enter takes the cursor to that line's start (the last line for a larger number), in view; Esc leaves it where it was; the keyboard back in the text. LaTeX: the same. |
| NV-19 | Filter the outline | Type in the outline's field | Its rows narrow to those with the text (Enter searches the project for it); figure captions read as plain text (`$C_8$` as C_8). LaTeX: the same, `\caption`s too |
| NV-20 | Rearrange an article's sections in the outline | Drag a heading's row; right-click it | A heading's row dragged moves its section among its siblings (to before the first sibling from the drop on, or after the last; a line shows where); a right click offers Go to, Move section up and Move section down. Each is one edit (ED-31), said in a toast with Undo ("Moved section “Beta” · Undo"); where it cannot move (out of its parent) the toast says so. A deck's slides keep their own menu (SL-02). LaTeX: `\section` and its kin (ED-31) |

## 12. Live sessions

| ID | Feature | How | Expected |
|---|---|---|---|
| LS-01 | Start a session | Share → Start a session | An invite code (`typstuff:…`) to copy. LaTeX: the same. |
| LS-02 | New code | Share → New code | The old code stops working (others must rejoin). LaTeX: the same. |
| LS-03 | Join | Session → Join with a code…, Welcome | Paste the code, pick your clone (or where to clone); joins. LaTeX: the same. |
| LS-04 | Join on start | `TYPSTUFF_JOIN=code` | Joins as soon as the project opens. LaTeX: the same. |
| LS-05 | Live editing | Two people type | Both see each other's edits at once. LaTeX: the same. |
| LS-06 | People in the session | Share dialog | Names, colours, who is the scribe. LaTeX: the same. |
| LS-07 | Leave | Session → Leave the session | Leaves; pushes what you wrote first if needed. LaTeX: the same. |
| LS-08 | Different commit | A peer on another commit | Listed but not synced. LaTeX: the same. |
| LS-09 | Offline | `TYPSTUFF_NETWORK=off` | Works alone; no network. LaTeX: the same. |
| LS-10 | Network settings | Settings → Network | Discovery servers, DHT bootstrap, STUN, TURN. LaTeX: the same. |
| LS-11 | Large projects | Big files | Catch-up in parts; no size limit. LaTeX: the same. |

## 13. Other people's cursors

| ID | Feature | How | Expected |
|---|---|---|---|
| RC-01 | In the editor | A peer moves | Their cursor and selection in their colour. LaTeX: the same. |
| RC-02 | On the pages | A peer moves | Their caret and selection drawn on the pages (LaTeX too) |
| RC-03 | Names | Settings → Collaboration → names | Names by their cursors, or not. LaTeX: the same. |
| RC-04 | Cursors on pages toggle | Settings → Show cursors on the pages | On or off for everyone's carets. LaTeX: the same. |
| RC-05 | Lossy channel | — | Cursor updates use the unreliable (UDP-like) channel. LaTeX: the same. |

## 14. Committing: the scribe, autosave, save and push

| ID | Feature | How | Expected |
|---|---|---|---|
| CM-01 | Scribe | Session with several devices | One device that can push commits for everyone (lowest device key). LaTeX: the same. |
| CM-02 | Autosave | Edit | About every 30 s (Settings) to `typstuff/live/<branch>`, pushed. LaTeX: the same. |
| CM-03 | Push after quiet | Stop typing for a minute (Settings) | One commit per author on the real branch. LaTeX: the same. |
| CM-04 | Save and push | Ctrl+S, File/Session menu, the save icon | Pushes now; others' Ctrl+S asks the scribe. LaTeX: the same. |
| CM-05 | Per-author commits | Several people edited | One commit each, authored by that person, committed by the scribe, with `Pushed-with: typstuff`. LaTeX: the same. |
| CM-06 | Save icon | Top bar | One icon for how safe the edits are, green only at the best state (saved in a folder, committed without a remote, pushed with one); blue for news, amber for conflicts, red for a failure. Hovering it opens the save popover; clicking keeps it open. LaTeX: the same. |
| CM-07 | Save popover | Hover or click the save icon | The steps (edited, saved, safety copy, committed, pushed; edited and saved in a folder) with the one reached, each explained on hover; then the commits it would make, with editable messages; Commit (and push) or Save to folder only. LaTeX: the same. |
| CM-08 | Remote moved | Someone pushed meanwhile | Fetch, merge, push; never forced. LaTeX: the same. |
| CM-09 | No push access | Can't push | Editing still works; someone who can commits for you. LaTeX: the same. |
| CM-10 | Push on quit | Settings → When quitting | Up to 15 s to push first. LaTeX: the same. |
| CM-11 | Pending edits | Crash or offline | Kept in the folder; counted as yours on reopening. LaTeX: the same. |
| CM-12 | What a save did | The first Ctrl+S (or File → Save and push) in a project | Once done, a toast: "Saved and pushed to origin", "Saved and committed" (no remote), "Saved" (no git), or that the push or commit failed or waits for conflicts. LaTeX: the same. |

## 15. Changes from outside and conflicts

| ID | Feature | How | Expected |
|---|---|---|---|
| CF-01 | Remote merge | A commit pushed from elsewhere | Merged into everyone's live text. LaTeX: the same. |
| CF-02 | Conflict cards | Overlapping changes | Cards in the editor: Keep this / Keep both / Edit by hand. LaTeX: the same. |
| CF-03 | Conflict banner | Conflicts present | Banner with Next. LaTeX: the same. |
| CF-04 | Push waits | Unresolved conflicts | Pushing waits until resolved. LaTeX: the same. |

## 16. Authorship

| ID | Feature | How | Expected |
|---|---|---|---|
| AU-01 | Author margin | Settings → In the margin, View menu | Lines coloured by who last wrote them (git blame + session). LaTeX: the same. |
| AU-02 | Person colours | — | Each person has a stable colour, used everywhere. LaTeX: the same. |
| AU-03 | Identity | Settings → Account | Name and email (default: git's). LaTeX: the same. |

## 17. History

| ID | Feature | How | Expected |
|---|---|---|---|
| HI-01 | History panel | Rail → History, Ctrl+Shift+H | Pushes grouped, with per-author commits; unpushed edits at the top. LaTeX: the same. |
| HI-02 | Filters | All / This file / Mine | Filters the list. LaTeX: the same. |
| HI-03 | File history | Files panel or Session menu → History of this file | Only that file's commits. LaTeX: the same. |
| HI-04 | Commit detail | Click a commit | Changed text files line by line; added/removed/binary files by size ("Added · 323.2 KB"). LaTeX: the same. |
| HI-05 | Big commits are fast | A commit adding many large files | Shows quickly; file contents are not read. LaTeX: the same. |
| HI-06 | Preview at a commit | Select a commit | The pages show the document as it was ("Showing …", Back to now); one page at a time its counter reads "Page 3 of 29" (a past version's pages are not read as slides). LaTeX: the commit built by a second PhiTeX session |
| HI-07 | Compare with now | Button | Diff from that commit to the current text. LaTeX: the same. |
| HI-08 | Restore | Button (with confirmation) | The session's text becomes the commit's, as your edit. LaTeX: the same. |
| HI-09 | Rows and groups | History panel | A commit's title in full on hover; a push named by its authors (as its rows are); saves in a row by one author with one message shown as one row ("3 saves"), showing what they changed together, its "+N −M" that change's (not each save's summed). LaTeX: the same. |

## 18. Settings, environment and launch

| ID | Feature | How | Expected |
|---|---|---|---|
| ST-01 | Settings dialog | Ctrl+, | Account, Editor, Collaboration, Network, Packages and fonts. LaTeX (a build with its engine): the engine of documents naming none (pdfLaTeX or XeLaTeX; `% !TEX program` wins), TeX Live's folder (empty: the PATH's; what is found shown under it, put first on the PATH), Shelf's downloads without TeX Live, and box warnings listed or not; the first three apply the next time typstuff starts |
| ST-02 | Persistence | Change, restart | Kept in the data folder's `settings.json`; bad values clamped. LaTeX: the same. |
| ST-03 | Environment | `TYPSTUFF_*` variables (see README) | Take precedence over settings. LaTeX: the same. |
| ST-04 | Data folder | `TYPSTUFF_DATA_DIR` | Keys, settings, secrets, package cache there; moved over once from the app's old data folder (from before it was renamed). LaTeX: the same. |
| ST-05 | Dev launcher | "typstuff (Dev)" desktop entry | Starts the local dev build. LaTeX: the same. |
| ST-06 | Screenshot mode | `TYPSTUFF_SCREENSHOT=file.png` | Saves the window after a delay and quits (for testing). LaTeX: the same. |
| ST-07 | Start screen | `TYPSTUFF_SCREEN` | Opens on a given screen (testing). LaTeX: the same. |
| ST-08 | Push on quit | Settings | See CM-10. LaTeX: the same. |
| ST-09 | Version | Welcome screen (bottom), Help → About typstuff | "typstuff 0.1.1". LaTeX: the same. |
| ST-10 | Updates | Started as an AppImage, with the network on | Checks GitHub's latest release; a newer one shows "Version X is available" with Update: downloads it beside the running one, checks its SHA-256, makes launchers run it, removes the old one, then Restart now. Other builds show Download (the release's page). A damaged download changes nothing. LaTeX: the same. |

## 19. Page-side editing widgets and the dock

Tools for the page side when the cursor is in a construct whose source is not visible or not
editable by typing on the page, in all three layouts. They show in the dock along the bottom of
the pages, never over the pages themselves. (The figure card's Replace file
dialog has not been tried in the app yet.)

| ID | Widget | Expected |
|---|---|---|
| WG-01 | Call inspector | Typed controls for the parameters of the call at the cursor (lengths with units, colours, alignments, switches, text); in the dock, the whole call outlined on the page. LaTeX: for the commands of a static catalog (`\includegraphics`'s options, `\vspace`, `\hspace`, `\hypersetup`, `\geometry`), each option a `key=value` in its `[…]` (in its `{…}` for the last two), a bare key (`clip`) true |
| WG-02 | Spacer markers | `#v`, `#h`, `#pagebreak()`, `#colbreak()` get a margin marker the cursor can land on. LaTeX: `\vspace`, `\hspace`, `\smallskip`/`\medskip`/`\bigskip`, `\newpage`, `\clearpage`, `\pagebreak` |
| WG-03 | Table strip | In a table cell: insert/delete rows and columns (the cursor into a new row), merge cells, column widths, header row; on the pages Tab / Shift+Tab go to the next / previous cell, its text selected, and Tab in the last cell adds a row. LaTeX: in a `tabular` (`tabular*`, `tabularx`, `longtable`, `array`): the row written again one a line, the column specification's letters the widths, a merge a `\multicolumn` (to the right only: a row span needs the multirow package), the header a rule under the first row (`\midrule` with booktabs' rules, else `\hline`); the rules between rows kept, a `\\[2pt]`'s space dropped |
| WG-04 | Reference card | `@label` / `#ref`: label picker, supplement, Go to. LaTeX: on a `\ref{…}` and its kin |
| WG-05 | Citation card | `@key` / `#cite`: search the .bib by title/author, supplement, form. LaTeX: on a `\cite{…}` and its kin, its key only (its page and form are written in the source) |
| WG-06 | Label chip | Add or rename a label on headings, figures, equations; renaming updates every reference. LaTeX: a heading's chip is the `\label{…}` right after its command |
| WG-07 | Figure card | Replace image, width, placement, kind, label. LaTeX: in a `figure`: its `\includegraphics`'s file (Replace…), the width as a share of the line (`0.8\linewidth`), the placement (`[h]`, `[t]`, `[b]`, `[p]`, `[htbp]`, or none), the label |
| WG-08 | Footnote card | The footnote's text, editable at its marker, wrapped (the field grows to four lines, then scrolls); Esc in the footnote's text on the pages goes back after its mark. LaTeX: `\footnote{…}`, its text as written |
| WG-09 | Document style panel | Set rules with the same parameter editors; a length's number keeps room for its digits ("22.5") at the panel's narrow widths, the parameter's name giving way. LaTeX: the preamble's settings instead: the class's options, geometry's, hyperref's setup, `\setlength`s and font packages, each value edited where it is written, an option added to a group's list |
| WG-10 | Generated card | On text made by code: where it comes from, Ctrl+Enter to the source. LaTeX: `\tableofcontents`, `\listoffigures`, `\listoftables`, `\printbibliography`, `\bibliography`, `\maketitle`, `\titlepage`, `\printindex` say what they are made from |
| WG-11 | Marks with cards | The mouse over a citation, reference or footnote mark on the pages | Underlined on a faint ground; a click on it with the cursor already there opens its card (a double click still does). LaTeX: the same, on `\ref`, `\cite` and `\footnote` marks |
| WG-12 | Table tools as icons | In a table cell | Grouped icon buttons (Rows: above, below, delete; Columns: left, right, delete; Cells: merge right, merge down, split; header row), each drawn as a small table showing what it acts on, its tip above it. LaTeX: the same on a tabular, but merging down (WG-03) |
| WG-13 | Marker tips beside | Hover a `#v` (↕) marker | Its tip shows beside it at its height, not over the lines below. LaTeX: the same for `\vspace`'s marker |
| WG-14 | Which style rule applies | Rail → Document style | Rules grouped by where they apply (the whole document from each rule on, inside a block such as `#slide[…]`, a show rule's elements); a rule a later one of the same kind in the same place sets again is noted ("Overridden: a later rule (line 3) sets the same again", or the arguments set again), the overridden one faded. LaTeX: the preamble's settings instead (WG-09) |
| WG-15 | Text size on slides | Document style in a deck | A typslides deck: its body text's size is typslides' `font-size` (`#show: typslides.with(font-size: 22pt)`), or a rule for text; touying and polylux: a rule for text. Beamer: none (its font size is the class option, in the style panel) |

### The dock

Along the bottom of the pages: the path to the cursor and the tool for one of its steps.

| ID | Feature | How | Expected |
|---|---|---|---|
| PD-01 | The path to the cursor | Page side, cursor anywhere | The section, then each call around the cursor (Figure › Table, Block › Emphasis…), then a reference, an equation, an error or completions; the innermost step's tool below it (nothing is outlined on the pages); in plain text only the section and no tool. A long path loses its start (faded), never the innermost steps or the zoom. LaTeX: its commands and environments, named (Emphasis, List, Table, Equation…), else as written; they have no cards yet, and only its links open one |
| PD-02 | Another step | Click a step; Alt+Shift+Up / Alt+Shift+Down | That step's tool (a figure's around its table); it holds while the cursor stays inside the step, the innermost again once it leaves. LaTeX: the same; commands with no card are steps that only say where the cursor is, and the innermost with one shows (a frame's tools on an `\item`) |
| PD-03 | Select a step | Double-click it | Selects all of its source. LaTeX: the same. |
| PD-04 | Fold | The chevron on the right | Only the path stays; the chevron brings the tool back. The keyboard stays with the text through clicks in the dock. LaTeX: the same. |
| PD-05 | Completions | Page side, type `#` | The list in the dock, as tall as its entries, in every layout; Enter, Tab, arrows and Esc as in the source. LaTeX: the same, on `\` |
| PD-06 | Errors | Page side, cursor in an error, typing paused | The message, hints and what the pages show meanwhile; Make it a plain < (or @, $, *, _, [, ( ) for a character that was not meant as markup. LaTeX: the same, TeX's message and hints, without the quick fixes (they are Typst's) |
| PD-07 | Steady | Move along text with links, references, tables | The dock grows at once but shrinks only once the cursor rests, so the pages do not bounce; my cursor kept in view above it; one page at a time, the page keeps its size and place whatever the dock shows. LaTeX: the same. |
| PD-08 | Steady across sides | Switch to the source and back | The dock keeps its height while the source is active (its tool gone), so the pages do not resize; back on the pages it follows the tool again. LaTeX: the same. |

## 20. Performance guarantees

Measured on a 330 KB, 91-page document; regressions here are bugs. LaTeX's, measured on this
laptop (2026-12-06) with a 330 KB, 136-page article (`tst_latex_performance`, the tests run at
`nice -n 19`) and the corpus (`tst_latex_corpus`), follow each row.

| ID | Guarantee | Expected |
|---|---|---|
| PF-01 | Keystroke to page | About 90 ms (compile ~50 ms, page render ~8 ms). LaTeX: about 130 ms (an edit's build ~35 ms, the key itself ~60 ms on the interface thread); the corpus's edits build in 7–40 ms. The first build is slow (36 s for the 136 pages, 0.1–8.6 s for the corpus), and a preamble edit builds everything again (~7 s here): the known exception, said in the status bar |
| PF-02 | Typing never stalls | No per-keystroke work over the whole document on the interface thread: a document with no slide call is not read for slides, the outline's slides are read once per compile, and misspelt words are placed on the pages a few at a time. LaTeX: the same; its syntax tree is parsed once a text (the last two texts' trees kept: the typed one and the one the pages were built from), not once a question |
| PF-03 | Caret placement | A few ms (searches only the pages showing the text). LaTeX: about 0.5 ms |
| PF-04 | Selection on the pages | ~30 ms for a selection across pages. LaTeX: ~3 ms for a selection over four sections |
| PF-05 | Background work | Colours, toolbar styles, history and past-commit files are read off the interface thread. LaTeX: the same; PhiTeX builds on the compiler's thread, its warnings made when typing pauses |
| PF-06 | Fast typing | Edits during a compile join the next one; no queue builds up. LaTeX: the same (an edit's build is short enough that each key usually gets its own) |

## 21. AI assistant

The design and what comes later: [ai.md](ai.md).

| ID | Feature | Where / how | Expected behaviour |
|---|---|---|---|
| AI-01 | Requests in the text | `#ai[a question]`, `#ai-conversation[a question]`; the toolbar's two AI buttons | Compile without an import (typstuff's library has them); on the pages, a question is a sparkle badge (light while it waits, filled once answered; a click on it lands in it), a conversation a block of its questions and answers typeset on the page. LaTeX: `\ai{a question}` and `\aiconversation{a question}`, the parts as brace groups (`\ai{q}{the answer}{a follow-up}`); inserting one loads `typstuff.sty` and writes it beside the main file where the project has none (compiled elsewhere the requests add nothing); in typstuff the badge and the conversation are drawn as on Typst's pages |
| AI-02 | Sending | Its card in the dock under the pages (Send, Enter), the AI button's popover (Send all) | The tool runs once, in the project folder, with typstuff's MCP server (through `typstuff --mcp`); it answers with `reply` (the thread grows: `#ai([question], [answer])`); errors and a run that answered nothing are said in the popover and the card. LaTeX too: the answers are LaTeX, its braces checked |
| AI-03 | The card | The cursor in a request on the pages | The question to write while it is not sent; once sent, a question's thread (its answers' strong, emphasis and numbered items drawn) and a box for a follow-up; the edits it asked for, with Accept and Reject; a conversation's answers are on the page; a question written in the source and not sent yet is named, and Send sends it; Working with Stop; Remove. LaTeX too: the answers shown with their `\textbf`, `\emph`, lists and headings drawn |
| AI-04 | Tool | AI button → Tool | Claude Code (one-shot, only typstuff's tools, its session resumed per project) or a custom command with `{prompt}` and `{mcp_config}`. LaTeX: the same; the assistant is told the file's markup is LaTeX (phase 10) |
| AI-05 | History | AI button → History | Each project's requests, answers, proposed edits and outcomes in `.typstuff/ai/history.jsonl`; local only (ignored by git, the default) or shared (committed with the project). LaTeX: the same; the assistant is told the file's markup is LaTeX (phase 10) |
| AI-06 | The conversation | Rail → AI | The project's AI history as a thread, oldest first (messages, replies, proposed edits, what became of each request); the open requests with their state, each going to its place. LaTeX: the same; the assistant is told the file's markup is LaTeX (phase 10) |
| AI-07 | Asking in the panel | The AI panel's box: "Ask, or ask for an edit…", Enter | A chat request with the file, the cursor's line and the selection; the tool runs as for `#ai` requests and answers in the thread (`chat_reply`). LaTeX: the same; the assistant is told the file's markup is LaTeX (phase 10) |
| AI-08 | Proposed edits | The agent's `propose_edit(path, old_text, new_text)`; Accept or Reject in the thread | Nothing changes until Accept, which applies it as an ordinary edit (Ctrl+Z undoes it); Reject drops it; both in the history; an `old_text` that is not in the file exactly once is refused. LaTeX: the same; the assistant is told the file's markup is LaTeX (phase 10) |
| AI-09 | Edits in the source | Proposed edits in the open file; the cursor in one | The text an edit replaces tinted and underlined in purple; at the cursor a card with the old and new text, Accept and Reject; "Accept all" and "Reject all" in the panel when several wait; waiting edits are kept across restarts (read back from the history). LaTeX: the same; the assistant is told the file's markup is LaTeX (phase 10) |
| AI-10 | On a selection, from an error | Right button → AI assistant (Improve the writing, Shorten, Fix spelling and grammar, Translate…, Ask about the selection…; Ctrl+Shift+A); an error's card or the Problems list: Ask AI to fix | The selection (or the error's text, message and place) sent as a chat request; Translate and Ask open the box with a draft. LaTeX: the same; the assistant is told the file's markup is LaTeX (phase 10) |
| AI-11 | Stop | The panel while the tool runs: Working…, Stop | The run is ended, what was sent waits no more, no error is shown; the thread notes it. LaTeX: the same; the assistant is told the file's markup is LaTeX (phase 10) |
| AI-12 | Permissions | Claude Code asks (typstuff's `approve` tool, `--permission-prompt-tool`) before reading outside the project, running a command that changes something… | What it asks in a few words ("Read ../paper/01.intro.tex") with Allow and Deny in the AI panel, the dock's card and the AI button's popover (which opens by itself when the panel is closed); the run waits for the answer; allowed and denied calls in the history. LaTeX: the same; the assistant is told the file's markup is LaTeX (phase 10) |

## 22. Slide decks

A deck's slides are the calls at the start of a line whose name ends in `slide` (`#slide`,
`#title-slide`, `#focus-slide`… as typslides, polylux and touying name them), from the line to
the call's last bracket; in a touying deck without such calls, its `=` and `==` headings, each to
the next. Steps are `#pause`, `#uncover(…)[…]` and `#only(…)[…]`.

| ID | Feature | How | Expected |
|---|---|---|---|
| SL-01 | Commands on a slide | Cursor in a slide (either side): Ctrl+K "Slide: select it / duplicate it / delete it / move it up / move it down"; the same buttons in the dock above the slide's properties; Ctrl+Alt+Up / Ctrl+Alt+Down and Edit → Move the slide up / down | Select selects the whole call; the others are one edit of the whole call (one step to undo), the cursor keeping its place in the slide: a copy after it (the cursor in the copy), gone with its blank lines, or before the previous slide / after the next (what lies between stays in order). Outside a slide: a message, nothing changes. Deleted from the dock (or the page menu) the pages stay where the slide was: the cursor goes to the first text of the slide now there (the next, else the one before) and the dock shows its tools. After any of these (and a new slide, a speaker note), from either side or the outline, the pages show the slide the cursor is in once compiled. Each (palette, dock, outline) says what it did in a toast with Undo. Outside a slide the palette shows them greyed ("the cursor is not in a slide") and they do nothing. The dock's Select is a word; New slide has its own icon. Beamer: on a `frame` environment (its line's start to its `\end{frame}`) |
| SL-02 | New slides | Insert menu, palette's Insert section: New slide, New slide with a list revealed step by step, New slide with a formula | `#slide(title: [])[…]` (a heading in a touying deck of headings) after the slide the cursor is in, else at the cursor as a paragraph; the cursor in its title; Tab then goes on to the places in its body (each bullet's or the formula's words selected to type over), then after the new slide (its closing `]`), and then Tab is Tab again (also when the cursor has left the new slide). Beamer: `\begin{frame}{…}` … `\end{frame}`, the steps one as `\item<n->` items, the formula one as `\[ … \]` |
| SL-03 | Rearrange from the outline | Outline: drag a slide's row; right click → Move up, Move down, Duplicate, Delete | Dropped on a row, the slide goes before the first slide from that row on (a line shows where); the menu's are SL-01's commands, on that slide (its file opened first), its row marked while the menu is open; each says what it did in a toast with Undo ("Deleted slide “…” · Undo"), a drop too. Beamer: its frames too |
| SL-04 | Slides and steps in the counter | One page at a time, a deck in the open file | "Slide 5 of 7 · step 2 of 4" (the step part only for a slide of several pages), from the pages each slide's text shows on; a number typed in it goes to that slide. Ctrl+PgDown / Ctrl+PgUp (on the pages, in the source or the outline), and Ctrl+K "Next slide" / "Previous slide" go to the next or previous slide's first page, past the steps (continuous pages too); from the source the cursor goes to that slide's first text. The arrows under the pages step a page and, onto another slide, take the cursor to its first text (through a slide's steps it stays); their tips name Ctrl+PgUp (previous) and Ctrl+PgDown (next). With the source active, the page follows the cursor into another slide (a click, Ctrl+G, an Undo taking slides away), not while it moves within a slide or pages are looked at with the arrows or thumbnails. Continuous pages with the cursor on them: Ctrl+PgDown takes the caret to the next slide's first text, the page shown with the gap above it. The counter keeps one width (the longest it can read), so the arrows beside it stay put. Beamer: a frame's overlay pages are its steps (an `allowframebreaks` frame's pages are slides of their own; `\frame{…}` is a frame too, and a `verbatim` holding `\end{frame}` does not end one); a frame with no text of its own (a title page) takes the pages between its neighbours' |
| SL-05 | Slides of one title in the outline | Slides in a row with one title | "Title (2/3)", with the first words of each slide's body after it (and on hover). A slide with no title (or an empty one) reads "Untitled slide"; a title cut short shows whole on hover, under its row (the History panel's too). Beamer: titled by `\begin{frame}{…}`, `\frametitle` or `\frame{\frametitle{…}…}`; the first words without the title |
| SL-06 | Steps you can see | A slide with `#pause`, `#uncover`, `#only` | A small numbered marker just outside the page's left edge where each step starts (where its text first shows), its number the step's; steps starting at one height share one marker ("2,4", "2–5"; the tip lists them). Steps a slide asks for past its pages (an `#only("4")` inside `#uncover("3-")`: typslides counts only the steps of the `#pause` lines and the top-level `#uncover`/`#only`) get one amber marker "4?" at the top of the slide's last page, whose tip says they never show and to give the slide `subslides:`. In a typslides deck (its import read) a `#slide` / `#blank-slide` whose steps typslides would hide offers to show them: a click on that marker, or the dock's slide row "Show all 5 steps" (cursor in the slide), writes `subslides: 5` (5 the highest step any reveal in the slide names, "2-4" naming 4) as a named argument in the call's parentheses (added when the call has only its body; a `subslides:` too small or `auto` changed), one step to undo, with a toast. A `subslides:` past the steps (reveals taken away) marks the last page "+2" (pages that repeat the last step) and offers to lower it ("Lower subslides: to 3"), or to take it away with its comma ("Remove subslides: 5") when the top-level count already makes every step. A count that is an expression is left alone. Beamer: `\pause`, and `\only`, `\uncover`, `\visible`, `\onslide`, `\alt`, `\alert`, `\item` with an overlay specification (`<2->`, `<+->`); each marked on the frame's page for its step |
| SL-07 | Reveal from step | Dock, cursor on a bullet or paragraph of a slide: the "Reveal from step" field, Enter | Shows the step it appears at: the `uncover`/`only` around it, in markup (`#uncover("4-")[…]`) or in code (`uncover("4-", bullet[…])`, `uncover("4-")[…]`), else one more than the slide's `#pause` lines before it. A number changes that wrapper's step; in a slide of `#pause` lines, one of its own bullets or paragraphs moves by the `#pause` lines right above it (more for a later step, fewer for an earlier one; what follows moves with it, and no bullet is left showing); anything else is wrapped where it is, in the syntax valid there: `- #uncover("N-")[…]` after a list item's marker, `#uncover("N-")[…]` around a paragraph, `uncover("N-", …)` around an argument in code (a `#stack`'s bullet). Cleared, a wrapper goes and its text stays (a `[…]` block in code, a `#` call in markup). Disabled on a slide's own lines, a `#pause`, a statement (`#let`, `#set`) and a named argument. The nearest `uncover`/`only` counts at any depth when it wraps the thing alone (a caption in `uncover("2-", portrait("a.png", [Caption]))`), not when the thing is one of several arguments in it. The step typed is checked: a number up to one past the slide's last step; else a short message beside the field says why, and nothing changes. Beamer: an `\item` gets or loses `<n->`, an `\uncover`, `\only`, `\visible` or `\onslide` around the cursor has its step changed (cleared, the command goes and its text stays), and any other line is wrapped in `\uncover<n->{…}`; after `\pause` lines it shows one more than those before it (they are not moved) |
| SL-08 | Footnotes on animated slides | Footnote button's tip, the footnote card, in a slide with steps | Says that the footnote is numbered again on each step's page (Typst's and the package's doing). Beamer too |

## 23. Bug reports

For finding what goes wrong while using typstuff, and reproducing it later (by a person or an
agent). The report's folder is described in [bug-reports.md](bug-reports.md).

| ID | Feature | How | Expected |
|---|---|---|---|
| BR-01 | The setting | Settings → Editor → Bug reports | Shows the Record button in the top bar and the Help menu's entries. On by default in development builds, off in releases. LaTeX: the same. |
| BR-02 | Record | Record (top bar) or Ctrl+Shift+B; Help → Report a bug now for a snapshot without recording | A red dot and the time show while recording; Stop (or Ctrl+Shift+B again) opens Report bug. LaTeX: the same. |
| BR-03 | What is recorded | Keys, clicks, drags, the wheel, file and panel switches | Every window's input (one filter on the application), with times, window pixels and the item under the pointer or with the keyboard; keys in a password field are kept without saying which. LaTeX: the same. |
| BR-04 | Report bug | The dialog after a stop | A message field, what was recorded (time, events, files, screenshots, log lines), where it is kept; Save writes the folder, Discard (or closing) writes nothing. LaTeX: the same. |
| BR-05 | The report | `<data folder>/bug-reports/<date-time>/` | The message, build (version, commit, release or not), Qt, system, screens and windows, scrubbed settings, the interface's state, the project at the start (and its git commit and patch), the events, the log, screenshots, the changed texts at the end and a diff, and a Qt Quick Test skeleton. Help → Show bug reports opens the folder. LaTeX: the same. |
| BR-06 | Robustness | Open another project while recording | The recording stops and waits in Report bug, saying why; at most 20 000 events, 5000 log lines and 30 screenshots; the report is written off the interface thread and appears whole or not at all. LaTeX: the same. |
