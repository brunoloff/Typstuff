# typstuff — suggestions from testing

Ideas for improvements that came out of testing typstuff on a real slide deck (a talk made
with `typslides`). They are not bugs, or not only bugs; the bugs those rounds found are fixed.
Each entry says who raised it, why it matters and a concrete proposal.

Status: recorded 2026-12-01 and 2026-12-02, from four testers working in parallel, then rounds of
one tester at a time (round 12 on: an end user or an interface designer, on the article or the
talk). The four testers were:
- an experienced interface designer reviewing the whole interface;
- three end users:
  - A, who writes in the source, keyboard first;
  - B, a PowerPoint user who edits on the pages;
  - C, who restructures the deck.

Priority: **High** gets in the way of everyday work; **Medium** is a clear improvement;
**Low** is polish.

## Finding and moving around

- **Done – Find in the file, and replace.** Ctrl+F opens a find bar over the source (Enter,
  Shift+Enter, F3 and Shift+F3 step, "N of M", the matches marked in the source and on the pages,
  Esc back to the text); Ctrl+H shows its replace field (Replace, All, each one step to undo). The
  project search moved to Ctrl+Shift+F and replaces too: every match listed with what it
  becomes, ticked or not, then one Replace whose edits go to everyone and can be undone in each
  file (Edit, View and the palette say so). The panel's headline counts what the files' headings
  count ("15 matches on 13 lines": a line of two is one row, marked "×2"; replacing lists each),
  and the replace preview reads "~~old~~ → new". The find bar's marks go with their file (they
  were placed in the next file's shorter text, out of its range: Qt's "Position out of range").
  A match in text shown on several pages (a slide's title on each step) is marked just there on
  each: the pages it showed on were taken as one selection running on from page to page, so the
  first ran to the line's end and those between covered the whole title. Unless Match case is
  on, a replacement takes each match's case: capitalised, in capitals, and in lowercase for a
  lowercase match (replacing "Prover" with "Refuter" turned "designer-prover" into
  "designer-Refuter": round 27); one with capitals past its first letter ("LaTeX") stays as typed.
  - Raised by: A, the designer, round 16, round 24, round 25 and round 27 (round 16 renamed `phi` to `psi` by ten rounds of click and
    retype; a project-wide replace, with a preview of each change, would have been one step).
- **Done – Text in the command palette.** Ctrl+K now ends its list with "Search the project for
  '…'", so text that names no command still leads somewhere.
  - Raised by: round 10 and round 12.
- **Done – Insert commands for an article.** An Insert menu (top bar, and Insert ▾ at the end of
  the toolbar) and an Insert section in Ctrl+K: Theorem, Lemma, Corollary, Definition, Proof,
  Numbered equation with a label (`eq-1`, …), Citation, Reference, New bibliography entry, Speaker
  note. They call the project's own `theorem`, `proof`, … when it defines or imports them (ctheorems,
  lemmify, theorion), else write a numbered figure of that kind (a reference reads "Theorem 1")
  and a proof ending in a square, with no package; a selection goes inside. Completions of
  functions already inserted Typst's snippet with the cursor in the first placeholder; a name
  the project does not define (`#theo` in a plain article) still completes bare, as Typst knows no
  such function. The menu's items belong to the menu's list of rows (round 23 saw a click on one
  do nothing, and once an empty menu, after a save: items made without a parent were
  garbage-collected; round 24's log said items made with the menu as parent were outside any
  scene), and its order (a deck's or an article's) changes only while it is shut. Tab goes
  through each insert's places and then out of it (a project's theorem: its statement, then after
  it, written `#theorem[…]` without the `name: none` round 26 found noisy; a proof's statement; a numbered
  equation's label; a table's cells row by row), after which Tab is a tab again. In an article
  Ctrl+K shows no deck's inserts or slide commands, and a query naming an insert ("proof",
  "equation") lists the inserts first. A block insert (theorem, proof, definition, table, figure,
  new slide) never splits a heading or a paragraph: on an empty line it goes at the cursor, a
  selection becomes its content, and on a line with text it goes after the cursor's paragraph (on
  a heading's line, after the heading: round 26 saw a theorem land inside a heading's title),
  with a blank line around it. A numbered equation, often part of a sentence ("we have $ x = y $
  <eq:1> and so"), goes at the cursor instead, at the end of a word the cursor is in and apart
  from the words around it; on a heading's line, after the heading.
  - Raised by: round 12, round 24, round 26.
- **Done – What a reference will read.** The `@` completions show beside each label what a
  reference to it reads ("Equation 15", "Table 1"), worked out from the latest compile as Typst's
  own reference is (counters set by the document included). Raised by: round 20.
- **Done – Citations and bibliography entries.** The `@` completions list the .bib keys with their
  titles beside the labels (Typst gave them once a `#bibliography` is compiled), each marked
  with its authors and year ("Levin et al. 2009", from the .bib; round 26) before its title; Insert → Citation offers the keys alone. Insert → New bibliography entry… asks type,
  key, author, title and year, appends the BibTeX to the file `#bibliography` reads (else to a
  .bib named in the form, made when new, adding `#bibliography` at the end of the main file) and
  cites it at the cursor; a key in use is refused. The citation never runs into the words around
  it (a space before and after when they are words), and is not typed in math, code or raw text,
  where `@key` is no citation: the toast says "Added doe2020 to refs.bib — not cited: the cursor
  is in math". The toast has Undo, which takes back the citation, the entry and a
  `#bibliography` added (the editor's Ctrl+Z reaches only the citation, the entry being in
  another file). The form marks a refused field in red with why under it (no author or key, a key
  in use or not a key, no .bib file), and the author has the keyboard from the start (keys typed
  as it faded in were lost); the empty key field shows the key it will use. `@` typed at a word's
  start in markup opens the references (as `#` opens functions), narrowed as you type (`eq:` too);
  not in math, code, strings or raw text, nor in an address (`a@b`).
  - Raised by: round 12, round 24.
- **Done – Go to a slide.** The page counter under the pages takes a number (click it, or Ctrl+G
  on the pages, in continuous pages too; type, Enter). One page at a time, a strip of the pages'
  thumbnails runs above them (View → Hide / Show page thumbnails, which in continuous pages is
  not greyed but says "(single page)" and sets it for then), the page shown outlined, a click
  showing another; they are drawn small, only as the strip comes to them.
  - Raised by: B, round 14 and round 24.
- **Done – Left and Right in menus.** In an open menu of the top bar, Left and Right open the
  menu beside it (round from Help to File); Right on a submenu's row opens the submenu.
  - Raised by: the designer.

- **Done – Tight lists from the toolbar.** The bullet and numbered buttons (and Ctrl+Shift+8 /
  Ctrl+Shift+7) on paragraphs separated by blank lines make a tight list, the blank lines gone;
  taken off a whole list, the items become paragraphs again with a blank line between, and taken
  off one item, nothing is added. Raised by: round 18.
- **Low – Wrapped lines indented.** A wrapped line's continuation starts at the left edge.
  Proposal: a hanging indent to the line's own indentation. Proposal, still open: Qt's text
  document indents a block only through its block format, and every block-format change goes
  into the document's undo stack (Ctrl+Z would undo invisible format steps, or the format's
  upkeep after an undo would drop the redo steps, and the per-file undo replays steps as text);
  it needs an indent the text layout applies without editing the document. Raised by: round 17
  (designer).
- **Done – The dock's table tools.** One row of icon buttons in groups (Rows: above, below,
  delete; Columns: left, right, delete; Cells: merge right, merge down, split; the header row),
  each a small table showing the row, column or cells it acts on, its tip above it. Raised by:
  round 17 (designer).
- **Done – Faster through long decks.** One page at a time, Shift+wheel turns five pages a notch
  (stopping at the ends). Raised by: round 13 (designer).

## Slides, steps and the outline

- **Done – Slide commands.** With the cursor in a slide (a `#slide`-like call, or a touying
  deck's heading), Ctrl+K "Slide: select it / duplicate it / delete it / move it up / move it
  down", and the same buttons in the dock above the slide's properties; each is one edit of the
  whole call, one step to undo, and says what it did in a toast with Undo, as the outline's do.
  Outside a slide the palette shows them greyed ("the cursor is not in a slide") and they do
  nothing. The dock's Select is a word (no icon said it apart from New slide's), its other
  buttons' tips say what they do to the source; New slide has its own icon (a page with a plus).
  Insert (menu and palette) has New slide, New slide with a list revealed step by step and New
  slide with a formula, after the cursor's slide; Tab goes through a new slide's places and then
  out of it, after its closing `]` (it typed a tab after the last place), then Tab is a tab. In a
  deck Insert and the palette leave out an article's theorems and proof (an equation, citations
  and references stay). Ctrl+Alt+Up and Ctrl+Alt+Down move the slide at the cursor up or down
  from either side (Edit → Move the slide up / down, the palette and the dock's tips name them;
  Alt+Up / Alt+Down still move lines, items and sections). Raised by: round 14 (and C), round 25,
  round 27.
- **Done – Steps you can see.** A small numbered marker at the page's left edge where each step
  starts (`#pause`, `#uncover`, `#only`), its number the step's. Steps a slide asks for that its
  pages never reach get an amber "4?" marker at the top of the slide's last page, whose tip says
  so and suggests `subslides:`. Raised by: round 18, round 27.
- **Done – Steps inside another `#uncover` or `#only`.** typslides counts a slide's pages from its
  `#pause` lines and the `#uncover` / `#only` at the slide's top level, so `#only("4")` and
  `#only("5-")` inside `#uncover("3-")` make a slide of 3 pages (the Typst CLI makes the same 3).
  In a typslides deck the amber "5?" marker and the dock's slide row offer "Show all 5 steps",
  which writes `subslides: 5` in the slide's call (one step to undo); a `subslides:` larger than
  the steps need is marked "+2" on the last page and offered lowered, or taken away when the
  top-level count suffices. Raised by: round 27.
- **Done – Speaker notes.** Insert → Speaker note puts `// NOTE: ` on a line of its own (in a
  slide, at the end of its body before its closing `]`, not in the middle of a list), and the
  source draws such comments in amber on a pale ground, apart from other comments. The dock's
  slide row shows a notes button on a slide that has some, which goes to its `// NOTE:` line in
  the source (it looked like a button and did nothing). They stay comments: nothing shows them
  in a presenter view. Raised by: round 14, round 23, round 25.

- **Done – Reorder, duplicate and delete slides from the outline.** A slide's row is dragged to
  another place (a line shows where; it goes before the first slide from that row on), and a
  right click offers Move up, Move down, Duplicate and Delete, each one edit of the whole call;
  the row right-clicked is marked while the menu is open, and each says what it did in a toast
  with Undo ("Deleted slide “…” · Undo"). After any edit of slides (the outline's, the dock's,
  Insert's new slides) the pages show the slide the cursor is now in. Raised by: C, the designer
  and round 23.
- **Done – Slides and steps in the counter.** One page at a time, a deck's counter reads
  "Slide 5 of 7 · step 2 of 4" (from the pages each slide's text shows on), and a number typed
  in it goes to that slide. Ctrl+PgDown / Ctrl+PgUp (on the pages, in the source or the
  outline), and Ctrl+K "Next slide" / "Previous slide", go to the next or previous slide past its
  steps; from the source the cursor goes to its first text. The arrows under the pages (their
  tips name Ctrl+PgUp on the previous one, Ctrl+PgDown on the next: round 27 read the next's tip
  as the previous's, which it is not, it shows above the next) take the cursor along onto another slide, so the counter and the cursor
  agree. A past version's pages (History) are counted as pages, "Page 3 of 29". Only for a deck
  in the file open in the editor. One page at a time with the source active, the page follows
  the cursor into another slide (a click in the source, Ctrl+G, an Undo of a duplicated slide,
  which left "Slide 7 of 7" with the cursor in slide 6); moving within a slide, or looking at
  other pages with the arrows or the thumbnails, leaves the page alone. With continuous pages
  and the cursor on them, Ctrl+PgDown also takes the caret to the next slide's first text (it only
  scrolled), and a page gone to keeps the gap above it instead of sitting flush with the top.
  The counter keeps one width, the longest it can read, so the arrows beside it stay put. Raised
  by: B, C, the designer, round 23 and round 25.
- **Done – Slides of one title in the outline.** They read "Title (2/3)", with the first words
  of each slide's body after the title (and on hover). Raised by: A, B, C and the designer.
- **Done – Footnotes on animated slides.** On a slide with steps, the footnote card says the
  note is numbered again on each step, and so does the footnote button's tip. Raised by: B.

- **Low – Outline titles as shown.** Repeats now read "(2/3)" (above). Proposal, still open: a
  title written with a macro (`#ACZ`) shows the macro's name without its `#`, not the typeset
  text; the macro's glyphs come from its definition, so reading them needs the engine to
  find what the compiled page shows for the title. Raised by: round 13 (designer).

## Editing in the source

- **Done – Closing brackets typed for you.** In the source, `(` `[` `{` `"` and `$` type their
  closer too; typing the closer right before it steps over it, Backspace right after the opener
  takes both, a selection goes between them; not before a word. Settings → Editor → Brackets turns
  it off. On the pages, where brackets show nothing, Backspace right after a `]` takes what
  shows before it inside the brackets (`#only(5)[probe]` → `probe` loses its "e"), never the `]`
  alone (it left "Unclosed delimiter": round 27, after Ctrl+Enter from the source with the
  cursor after the `]`); right inside an empty `[]` both go, as in the source. Raised by: round 13
  (designer), round 27.
- **Done – The parameter card beside the code.** Ctrl+Space's card goes to the right of the
  line when the lines it lies beside leave room (narrower, down to 300 px, if need be), else
  under the line as before. Raised by: round 13 (designer).

## Editing on the pages

- **Done – Reveal steps from the dock.** On a bullet or paragraph of a slide, the dock's
  "Reveal from step" field shows the step it appears at and (Enter) changes it: the
  `uncover`/`only` around the cursor, written in markup (`#uncover("4-")[…]`) or in code
  (`uncover("4-", bullet[…])` in a `#stack`), has its step changed or, cleared, goes. In a slide
  revealed by `#pause` lines, its own bullets read their step from the pauses before them and
  move by the `#pause` lines right above them (what follows moves too): an `#uncover` there
  would leave the bullet's marker showing at the steps before, as Typst's `hide` does for list
  markers. Anything else is wrapped where it is, in the syntax valid there: `- #uncover("N-")[…]`
  after a list item's marker, `#uncover("N-")[…]` around a paragraph, `uncover("N-", …)` around
  one argument in code. The nearest `uncover`/`only` around the cursor counts at any depth when
  it wraps the thing alone (a caption in `uncover("2-", portrait("a.png", [Caption]))` shows 2
  and edits it; a new uncover nested around the caption before), but not when the thing is one
  of several arguments inside it (a bullet of `only("2-", stack(…))`). The step typed is
  checked: a number, at most one past the slide's last step (99 wrote 98 `#pause` lines); else
  the field says why beside it and keeps the keyboard. Raised by: round 17 (designer), round 23,
  round 25.
- **Done – Display math by a click, and Enter after it.** A click on a display equation's own
  area opens its field as on inline math, also at its right edge, where the place found was after
  its closing `$` (the equation's area counts, a little round it; a click well beside it still
  stays out). Enter with the cursor at a display equation's end makes the new paragraph after
  its label, never between `$` and `<eq:…>`. Fixing a formula's error in the dock no longer
  scrolls the pages to put the cursor a third of the way down when it was in view (the view
  given back after an error moved them some 300 px). Raised by: round 24.
- **Done – The math field opening by itself.** The arrows stop in a formula with the math field
  shut, and the next arrow passes the formula whole; a click on the formula or Enter opens the
  field, and an arrow out of it closes it. Raised by: round 17 (designer).

- **Done – Moving whole sections.** Alt+Up and Alt+Down with the cursor on a heading's line (in
  the source or on the pages) move the whole section, the heading to the line before the next
  heading of its level or higher, past the neighbouring section of the same level, never out of
  its parent section; one step to undo (it moved the heading alone, its paragraphs falling into
  the section before). In an article the outline does the same: a heading's row dragged among its
  siblings, and a right click's Go to, Move section up and Move section down, each said in a
  toast with Undo ("Moved section “…” · Undo"), as a deck's slides. Raised by: round 26.
- **Done – The same structural keys on both sides.** Alt+Up and Alt+Down move the paragraph (or
  list item) on the pages and the line in the source; a whole paragraph passes the next one with
  the blank line kept. The dock's steps moved to Alt+Shift+Up and Alt+Shift+Down. In a list
  revealed by `#pause` lines a list item trades places with the next item past the pauses, which
  stay where they are: the steps stay in place and the items go through them in their new order
  (Alt+Up moved the `#pause` line, and a drag left two items at one step). Plain lines move as
  before.
  - Raised by: the designer, round 12 and round 25.
- **Done – Moving a paragraph with the mouse.** A handle shows in the pages' left margin beside
  the paragraph or list item under the mouse; dragged, a line shows where it goes, and dropped on
  another block it moves after it (down) or before it (up), by Alt+Up / Alt+Down's steps (never out
  of its slide), one step to undo. Raised by: round 12.
- **Done – Splitting a bullet.** The first time the list button (or the style menu) makes a list
  of a paragraph, a note under the button says that Enter splits an item, Enter on an empty item
  ends the list and Tab indents; the settings remember it was shown. Raised by: round 12.
- **Done – A context menu that knows the pages.** Right-click on the pages adds Show in source,
  Move item up and Move item down (Alt+Up / Alt+Down, greyed where the item cannot move) and, in a
  slide, Duplicate slide and Delete slide. The place under the pointer is read before the
  keyboard comes back to the text, and on text an animated slide shows on several pages the
  cursor goes onto the copy clicked: a right click just after typing in the dock's field scrolled
  the pages to the copy the cursor had been on. Raised by: B, the designer and round 25.
- **Done – Parameters only on request.** The parameter card showed whenever the cursor rested
  in a call and covered the code being read. It now shows on Ctrl+Space in a call's parentheses
  (Ctrl+Space again, Esc or leaving the calls puts it away).
  - Raised by: C, round 10 and the user.
- **Done – The math field keeps its dollars.** The dock's math field edits what is between the
  `$`s, which stay: emptied, it leaves `$$` (for a new formula), and Backspace in the empty field
  takes the formula away. Raised by: round 20.
- **Done – Long footnotes in the dock.** The footnote field wraps, growing to four lines, then
  scrolls (Enter still applies, Esc leaves). Raised by: round 20.
- **Done – Fit-to-width and fit-to-page zoom.** A click on the zoom bar's percentage opens Actual
  size, Fit width and Fit page; while the pages are wider than the pane the sideways scroll bar
  stays shown.
  - Raised by: C and the designer.
- **Done – Spell checking.** Misspelt words of the prose (not code, math, raw text, labels,
  references, links or comments) get a wavy line in the source and on the pages of the file
  being edited, checked off the interface thread a moment after typing, with Hunspell and the
  dictionary of the language `#set text(lang: …)` names (the file's, else the main file's) when
  one is installed, else en_US. A right click on one offers corrections and "Add to the
  dictionary" (the user's word list, `words.txt` in the data folder); Settings → Editor →
  Spelling turns it off. Without Hunspell at build time, or a dictionary, it is simply off.
  F7 and Shift+F7 (Edit → Next / Previous misspelt word, listed in Help → Keyboard shortcuts)
  select the next or the previous misspelt word, from the source or the pages, round the ends.
  Raised by: B, round 26.
- **Done – Triple-click a bullet or sentence.** Help → Mouse on the pages lists the clicks (double:
  a word, triple: a line or bullet, Shift, Ctrl, a mark's card, the drag handle, a formula), and
  Alt+click selects the sentence (dragging on extends by sentences). Ctrl+click already goes to the
  source, so the sentence took Alt. Raised by: B.

## Images and figures

- **Done – A sensible size for inserted images.** After the image is chosen, "How wide?" offers
  Small (30%), Medium (60%, Enter) and Full width, written as `image("…", width: …)`; Esc inserts
  nothing. A height worked out from the room left on the page was not done: the layout of the
  slide around the cursor is not known to the editor.
  - Raised by: C.
- **Done – Clicking a drawing.** A click on text drawn by a function defined in another file (a
  `cetz` drawing's labels made in `figures.typ`) leaves the cursor in the file being edited, in
  the call that draws it (looked for between that file's text above and below the click, the
  function's own name first), and the dock offers "Go to the definition in figures.typ" while
  the cursor stays there. An included file's text still opens that file; Ctrl+click still goes
  where Typst says.
  - Raised by: round 8 and round 17.

## Saving and history

- **Done – Say when an export is done.** After Export PDF a toast says "Exported main.pdf (31
  pages)" with Open and Show in folder (the system's programs, through Qt). Raised by: round 14.
- **Done – Close project.** File → Close project sits by Quit, after Settings, and asks first when
  closing would leave edits uncommitted (in a repository, with edits since the last commit, and
  the settings not committing on quitting, or conflicts or a failed push in the way): they stay
  in the files and the safety copy. Raised by: round 19 (designer).
- **Done – Say what Ctrl+S does.** The first save in a project (Ctrl+S, File → Save and push)
  says what it did once it is done: "Saved and pushed to origin", "Saved and committed" in a
  repository without a remote, "Saved" in a folder without git, or that the push (or commit)
  failed, or waits for conflicts. Raised by: C.
- **Done – History labels.** A commit's title shows in full on hover; a push is named by its
  authors, as its rows are (it said the scribe's committer, the device's git name, which can be
  another name for the same person); saves in a row by one author with one message are one row,
  "3 saves", showing what they changed together, its lines added and removed being that change's
  (they were each save's summed: "+8 −2" over a diff of "+6 −0"). The welcome's recent cards
  are read again when the project closes: "last commit" was the one it opened at. Raised by: C,
  the designer and round 24.
- **Done – Files made by other programs.** An exported PDF appeared in the Files panel only after
  the project was opened again. The panel's refresh button now reads the folder again, and a
  file that is not part of the project (not text, and not in the commit opened: neither shared
  in a session nor committed, as an export) is greyer, "not part of the project", with a tip.
  Raised by: C.

## Layout and look

- **Done – Errors explained where they are.** The status bar names the first error after the
  count ("Unclosed delimiter (main.typ:3)"), a click going to it; F8 and Shift+F8 go to the next
  and previous error or warning (a label's references, when listed, keep F8). A stray `$` that
  took the next formula's `$` as its closer is marked where it is (the first paragraph with an
  odd number of `$`), its hint naming the line Typst reported. A problem inside a package's
  file is placed at the project's call that led to it (its hint names the package's file); one
  with no such call (typslides' "Unknown font family" warning) reads "(in @preview/…)" and a
  click lists the problems. A package's file is never opened (a click on that warning had opened
  `@preview/typslides:1.4.0/typslides.typ` as an empty editor that took typing: round 27), and
  the editor takes no typing in a file the project has no text for. Raised by: round 15
  (designer), round 27.
- **Done – Where the cursor is, in a multi-file document.** The top bar shows the heading the
  cursor is under after the file's name, and going to another file (Files, Ctrl+Tab, Back)
  takes the pages to its cursor's place. Raised by: round 15 (designer).
- **Done – Labels in the palette say what they label.** Ctrl+K shows "Table 3: Spectral gaps"
  beside `<tab:mixing>` (what a reference reads, and the caption or title), from the latest
  compile, and typing the caption finds the label. Raised by: round 15 (designer).
- **Done – A file seen for the first time at its top.** Opening a file not yet visited shows its
  top, the cursor at its start; a jump into it (search, Go to) still goes to its place, and each
  file visited keeps its own. Raised by: round 16.
- **Done – F3 in search.** F3 and Shift+F3 step through the matches from the text too: the find
  bar's while it is open, else the project search's. Raised by: round 16.
- **Done – Search options.** Match case (Aa) and whole word (ab) by the find bar's field and the
  search panel's; each file's heading in the panel gives its count, and the lines are cut at
  words around the match. Raised by: round 15 (designer).

- **Done – One width for the side panels.** Files, Outline, Search, Style and History share one
  width (the AI panel at least 320), which the line beside the panel drags (180 to 480 px) and
  the settings keep. Raised by: round 13 (designer).
- **Done – Which style rule applies.** The Style panel groups the file's rules by where they
  apply (the whole document from each rule on, inside a block such as `#slide[…]`, a show rule's
  elements) and notes, faded, a rule a later one of the same kind there sets again ("Overridden:
  a later rule (line 3) sets the same again"). Proposal, still open: the rules of the other files
  (a template's): the panel edits the file in the editor, and reading the others' rules needs
  the project's texts parsed for it. Raised by: round 13 (designer).
- **Done – Pages behind an error.** While the pages are the last good compile's (an error even
  marked code cannot compile), a small "Not up to date" badge shows at their top right, its
  tooltip saying why. Raised by: round 13 (designer).
- **Done – Tips that go away.** A tip goes when a menu or a dialog opens, and a hover that a menu
  closing gives back without the mouse moving shows none until the mouse leaves and comes back:
  the toolbar's "Strikethrough" came back over the menu bar after the Insert menu (opened by its
  key, the mouse resting on the button), and an outline row's whole title after a View menu item
  clicked over the outline, each staying while the user typed. Raised by: round 26.
- **Done – Why the toolbar is greyed.** A greyed button's tip says why: "Bold: formatting is for
  text; the cursor is in code", "…: not available inside math" (raw text and files that are not
  Typst likewise). Raised by: round 13 (designer).
- **Done – Single page sits high.** A page that fits is centred in the view above the dock's bar;
  a tool, opening, goes over its foot. Raised by: round 13 (designer).
- **Done – Feedback from Refresh.** The Files panel's refresh says "No changes in the folder"
  when it found nothing, and the folder is read again when the window comes back to the front
  (a moment later, not again within five seconds). Raised by: round 13 (designer).

- **Done – A steady dock.** The bar at the dock's bottom (path, page arrows, zoom) stays put, and
  switching to the source keeps the dock's height (its tool gone), so the pages do not resize;
  back on the pages it follows the tool again, shrinking once the cursor rests.
  - Raised by: the designer.
- **Done – Keyboard reach.** F6 and Shift+F6 go round the rail (Up, Down, Enter there), the side
  panel, the source and the pages; Alt+F, Alt+E, Alt+V, Alt+I, Alt+S and Alt+H open the top bar's
  menus; a ring shows the rail or toolbar button with the keyboard (Tab reaches the toolbar; a
  click never gives it the keyboard). Raised by: round 19.
- **Done – Cards on the pages.** A citation, reference or footnote mark under the mouse is
  underlined on a faint ground, and a click on it with the cursor already there (after a first
  click on it) opens its card; a double click still does. Raised by: round 19 (designer).
- **Done – Link and table tools.** The link button opens a popover with Address and Text (the
  selection), Tab between them, Enter writing `#link("…")[…]` (https:// added, a `<label>` kept);
  in a link it takes the link off, and Ctrl+Shift+K still wraps at once. The table button opens a
  size grid up to 8 × 8 (the mouse or the arrows, a click or Enter), with larger cells, the
  column numbers along its top and the rows' down its left, reading "3 columns × 4 rows" ("4 × 3
  table" read either way: round 26). Both are drawn on a card
  of their size under their button (they had no size: see-through, their rows crushed). Raised by:
  round 19 (designer), round 24.
- **Done – A list of the keyboard shortcuts.** Help → Keyboard shortcuts shows them grouped, read
  from the menus (the mouse's too) and the palette's commands, with the toolbar's and the text's
  own keys; it opened the palette before. Edit has "Go to line (on the pages: page)… Ctrl+G" and
  "Command palette… Ctrl+K" (it said "Go to… Ctrl+K"), and "Move line or item up/down"; the
  list has F6 / Shift+F6, F8 (errors, or a label's references), Tab through an insert's places.
  A test reads every Shortcut in the window and checks each listed key is one (Ctrl+N and Ctrl+Q
  were listed and bound nowhere: they now are). Raised by: round 24, round 25.
- **Done – The outline's field.** It filters the outline as you type ("Filter the outline"; Enter
  still searches the project for it), and figure captions read as plain text ("The cycle C_8",
  not `$C_8$`, emphasis and calls as their text). Raised by: round 24.
- **Done – Explain the small markers.** The dot by the main file says it is the one compiled
  (and how to compile another); the ↕ marker's tip shows beside it at its height; greyed
  toolbar buttons say why (above). Raised by: the designer.
- **Done – Font warnings that say what to do.** "Unknown font family" comes with a hint, on the
  cards and in the Problems list: install the font (and restart typstuff) or choose another in
  Document style. Raised by: C.
- **Done – Body text size on slides.** In a typslides deck, Document style says the body text's
  size is typslides' `font-size` (`#show: typslides.with(font-size: 22pt)`) or a rule for text;
  in a touying or polylux deck, a rule for text. Raised by: A.
- **Done – Console noise.** A page no longer in the document now draws nothing and says nothing
  (the picture shown stays until its page goes), so the log stays quiet. Raised by: A and the
  designer.
