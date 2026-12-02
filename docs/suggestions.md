# PeerType — suggestions from testing

Ideas for improvements that came out of testing PeerType on a real slide deck (a talk made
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
  file (Edit, View and the palette say so).
  - Raised by: A, the designer and round 16 (who renamed `phi` to `psi` by ten rounds of click and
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
  such function.
  - Raised by: round 12.
- **Done – What a reference will read.** The `@` completions show beside each label what a
  reference to it reads ("Equation 15", "Table 1"), worked out from the latest compile as Typst's
  own reference is (counters set by the document included). Raised by: round 20.
- **Done – Citations and bibliography entries.** The `@` completions list the .bib keys with their
  titles beside the labels (Typst gave them once a `#bibliography` is compiled), each marked
  "Citation"; Insert → Citation offers the keys alone. Insert → New bibliography entry… asks type,
  key, author, title and year, appends the BibTeX to the file `#bibliography` reads (else to a
  .bib named in the form, made when new, adding `#bibliography` at the end of the main file) and
  cites it at the cursor; a key in use is refused.
  - Raised by: round 12.
- **Medium – Go to a slide.** The page counter under the pages now takes a number (click it,
  type, Enter). Proposal, still open: Ctrl+G on the pages for it, and a strip of slide
  thumbnails in single-page view.
  - Raised by: B and round 14.
- **Low – Left and Right in menus.** In an open menu, Left and Right do not move to the
  neighbouring menu, as they do in most applications.
  - Raised by: the designer.

- **Low – Tight lists from the toolbar.** The bullet button on paragraphs separated by blank lines
  keeps the blank lines (a loose list in Typst, spaced more); removing an item leaves its blank
  line. Proposal: the button makes a tight list of consecutive paragraphs. Raised by: round 18.
- **Low – Wrapped lines indented.** A wrapped line's continuation starts at the left edge.
  Proposal: a hanging indent to the line's own indentation. Raised by: round 17 (designer).
- **Low – The dock's table tools.** Twelve text buttons in two rows, and tooltips that cover the
  next buttons. Proposal: grouped icon buttons, tooltips above. Raised by: round 17 (designer).
- **Low – Faster through long decks.** The wheel turns one page per notch in single-page view,
  slow for 44 pages. Proposal: Shift+wheel turns five. Raised by: round 13 (designer).

## Slides, steps and the outline

- **High – Slide commands.** Deleting a slide meant selecting about 28 lines with Shift+Down;
  new slides were typed by hand. Proposal: with the cursor in a `#slide`, commands Select slide,
  Delete slide, Duplicate slide, Move slide up/down (palette and the dock); New slide, New slide
  with a list revealed step by step, New slide with a formula. Raised by: round 14 (and C).
- **Medium – Steps you can see.** A `#pause` before a line, or a step of `uncover`, shows nothing
  on the pages, so it is easy to delete by accident. Proposal: a small step marker in the margin
  of the pages where a step starts, with its number. Raised by: round 18.
- **Done – Speaker notes.** Insert → Speaker note puts `// NOTE: ` on a line of its own, and the
  source draws such comments in amber on a pale ground, apart from other comments. They stay
  comments: nothing shows them in a presenter view. Raised by: round 14.

- **High – Reorder, duplicate and delete slides from the outline.** Restructuring a deck means
  selecting about 30 lines and cutting and pasting them, guessing where a slide ends.
  - Proposal: drag to reorder in the outline, plus a context menu with Move up, Move down,
    Duplicate and Delete. Each is a single edit of the slide's whole `#slide(…)[…]` call.
  - Raised by: C and the designer.
- **Medium – Slides and steps in the counter.** The page counter counts pages, including every
  animation step ("25 / 42"), while the slides number themselves ("5 / 7").
  - Proposal: for slide decks, show "Slide 5 of 7 · step 2 of 4". A "next slide" command
    would skip the steps.
  - Raised by: B, C and the designer.
- **Medium – Slides of one title in the outline.** These are now numbered "· 2" and "· 3",
  with the full title on hover.
  - Proposal: also show the first words of each slide's body, or its number.
  - Raised by: A, B, C and the designer.
- **Low – Footnotes on animated slides.** A footnote on a slide that repeats for its steps
  gets a different number on each repeat. This comes from Typst and `typslides`, not
  PeerType.
  - Proposal: a hint by the footnote button when the cursor is in an animated slide.
  - Raised by: B.

- **Low – Outline titles as shown.** A title written with a macro (`#ACZ`) shows the macro's
  name; repeats read "· 2". Proposal: the title's text as typeset, and "(2/3)" for repeats.
  Raised by: round 13 (designer).

## Editing in the source

- **Done – Closing brackets typed for you.** In the source, `(` `[` `{` `"` and `$` type their
  closer too; typing the closer right before it steps over it, Backspace right after the opener
  takes both, a selection goes between them; not before a word. Settings → Editor → Brackets turns
  it off. Raised by: round 13 (designer).
- **Low – The parameter card beside the code.** Below the cursor it covers the next lines.
  Proposal: to the right of the line when there is room. Raised by: round 13 (designer).

## Editing on the pages

- **Medium – Reveal steps from the dock.** On a bullet in a slide, nothing offers "reveal from
  step N": the author writes `#uncover("2-")[...]` by hand. Proposal: a "Reveal from step" field
  in the dock for a bullet or paragraph in a slide, writing or editing the `uncover`/`only` around
  it. Raised by: round 17 (designer).
- **Low – The math field opening by itself.** Moving the cursor through a formula with the arrows
  opens the math field in the dock, which takes room. Proposal: open it on a click or Enter, and
  close it on the next arrow out. Raised by: round 17 (designer).

- **Done – The same structural keys on both sides.** Alt+Up and Alt+Down move the paragraph (or
  list item) on the pages and the line in the source; a whole paragraph passes the next one with
  the blank line kept. The dock's steps moved to Alt+Shift+Up and Alt+Shift+Down.
  - Raised by: the designer and round 12.
- **Low – Moving a paragraph with the mouse.** Proposal: a drag handle in the margin of the
  pages beside the paragraph under the mouse. Raised by: round 12.
- **Low – Splitting a bullet.** After turning a paragraph into a list, Enter splits it into
  items; nothing says so. Proposal: a one-time hint by the list button. Raised by: round 12.
- **Medium – A context menu that knows the pages.** Right-click on the pages offers only
  Cut, Copy, Paste, Select all and AI.
  - Proposal: add Show in source, Move item up or down, and, in a slide, Duplicate slide.
  - Raised by: B and the designer.
- **Done – Parameters only on request.** The parameter card showed whenever the cursor rested
  in a call and covered the code being read. It now shows on Ctrl+Space in a call's parentheses
  (Ctrl+Space again, Esc or leaving the calls puts it away).
  - Raised by: C, round 10 and the user.
- **Low – The math field keeps its dollars.** Deleting the closing `$` in the dock's math field
  turns the rest of the paragraph into math (an error until it is typed again). Proposal: the
  field edits what is between the delimiters, which stay. Raised by: round 20.
- **Low – Long footnotes in the dock.** The footnote field cuts long text off at the right
  instead of wrapping. Raised by: round 20.
- **Low – Fit-to-width and fit-to-page zoom.** Above 100% a slide is wider than the pane, and
  the sideways scroll bar shows only while scrolling.
  - Proposal: "Fit width" and "Fit page" in the zoom menu, and a visible horizontal scroll
    bar while the page is wider than the pane.
  - Raised by: C and the designer.
- **Low – Spell checking.** Proposed by B. Wavy underlines on misspelt words, on the pages
  and in the source.
- **Low – Triple-click a bullet or sentence.** A triple click already selects a line.
  - Proposal: say so in the Help, and add a sentence selection (Ctrl+click?).
  - Raised by: B.

## Images and figures

- **Medium – A sensible size for inserted images.** An image inserted into a slide fills it
  edge to edge.
  - Proposal: insert with `height` set to fit the space left on the page, or ask for "small /
    medium / full".
  - Raised by: C.
- **Medium – Clicking a drawing.** A click on text drawn by a `cetz` function (a square's row
  label) goes to that text in `figures.typ`, as Typst's own preview does: the file changes
  without warning, and Page Down then walks `figures.typ`. Typst does not record which call in
  `main.typ` drew the shapes.
  - Proposal: on a drawing, stay in the file being edited at the call that encloses the drawing
    on the page, and offer "Go to the definition in figures.typ" in the dock.
  - Raised by: round 8 and round 17.

## Saving and history

- **Low – Say when an export is done.** After Export PDF nothing shows that the file was
  written. Proposal: a toast "Exported main.pdf (31 pages)" with Open and Show in folder.
  Raised by: round 14.
- **Medium – Close project.** It sits under Export PDF and closes at once (saving, so nothing is
  lost). Proposal: move it next to Quit, or confirm when there are changes not yet committed.
  Raised by: round 19 (designer).
- **Medium – Say what Ctrl+S does.** The File menu calls it "Save and push", and History says
  "pushed by …". A new user did not expect a push.
  - Proposal: a short toast after the first save, "Saved and pushed to origin". When no
    remote is set, say "Saved" only.
  - Raised by: C.
- **Low – History labels.** Commit titles are cut off in the list, and a group says "pushed by
  bruno" while its entries say "Tess Tester".
  - Proposal: the full title on hover; one identity per group; consecutive saves with the same
    message shown as one.
  - Raised by: C and the designer.
- **Done – Files made by other programs.** An exported PDF appeared in the Files panel only after
  the project was opened again. The panel's refresh button now reads the folder again.
  - Proposal, still open: show exported files greyed, as "not part of the project", since a
    file listed is shared in a session.
  - Raised by: C.

## Layout and look

- **High – Errors explained where they are.** An unclosed `$` turned the rest of a paragraph
  into math; the status bar said "2 errors" and nothing pointed at the place. Proposal: the
  first error's message in the status bar, clickable, F8 to the next; the error's line marked
  even when the error starts far from where it is reported. Raised by: round 15 (designer).
- **Medium – Where the cursor is, in a multi-file document.** Proposal: the section the cursor
  is in beside the file name in the title bar, and the pages following on every file change.
  Raised by: round 15 (designer).
- **Done – Labels in the palette say what they label.** Ctrl+K shows "Table 3: Spectral gaps"
  beside `<tab:mixing>` (what a reference reads, and the caption or title), from the latest
  compile, and typing the caption finds the label. Raised by: round 15 (designer).
- **Low – A file seen for the first time at its top.** Opening a file not yet visited shows its
  end (where loading the text leaves the cursor). Proposal: its top; the place kept for each file
  has to be put back after any jump into it, which makes the order of the two delicate.
  Raised by: round 16.
- **Done – F3 in search.** F3 and Shift+F3 step through the matches from the text too: the find
  bar's while it is open, else the project search's. Raised by: round 16.
- **Done – Search options.** Match case (Aa) and whole word (ab) by the find bar's field and the
  search panel's; each file's heading in the panel gives its count, and the lines are cut at
  words around the match. Raised by: round 15 (designer).

- **Medium – One width for the side panels.** Files and Outline are narrower than Style and
  History, so switching panels moves the source. Proposal: one width, kept when the person
  resizes it. Raised by: round 13 (designer).
- **Medium – Which style rule applies.** The Style panel lists rules (three alike `set par
  justify`) without saying where each applies or which wins. Proposal: group them by file and
  scope, and mark those overridden. Raised by: round 13 (designer).
- **Low – Pages behind an error.** While the document has an error the pages keep the last good
  version, and the counter can disagree with them. Proposal: a small "not up to date" badge on
  the pages. Raised by: round 13 (designer).
- **Low – Why the toolbar is greyed.** In code (`#v(0.1cm)`) the formatting buttons grey out, one
  character after the `)` they come back, and nothing says why. Proposal: a tooltip "Formatting
  is for text; the cursor is in code". Raised by: round 13 (designer).
- **Low – Single page sits high.** A page that fits is centred in the room kept for the dock's
  tools, so with no tool open it sits above the middle. Proposal: centre it in the visible area
  and let a tool cover its foot. Raised by: round 13 (designer).
- **Low – Feedback from Refresh.** The Files panel's refresh says nothing when nothing changed.
  Proposal: a short "No changes" toast, and a refresh when the window gets the focus again.
  Raised by: round 13 (designer).

- **Medium – A steady dock.** Switching between the source and the pages adds or removes the
  dock's tool, which resizes the pages. The bar at its bottom (path, page arrows, zoom) now
  stays put.
  - Proposal: also keep the tool area's height while the pages are active, or collapse it to
    the bar instead of removing it.
  - Raised by: the designer.
- **Medium – Keyboard reach.** No key moves between the rail, the panels, the source and the
  pages; Alt+F and Alt+E do not open the menus; focus is not shown on the rail and toolbar.
  Proposal: F6 to cycle the areas, Alt+letter for the menus, a focus ring. Raised by: round 19.
- **Medium – Cards on the pages.** A click places the cursor; a double click opens a citation,
  reference or footnote card; nothing shows that. Proposal: a hover underline on them, and the
  card on a single click when the cursor is already there. Raised by: round 19 (designer).
- **Low – Link and table tools.** The link tool inserts `#link("https://")[]`, and Tab does not
  move from the address to the text; the table tool always makes 2×2. Proposal: a small popover
  (address and text) for links, a size grid for tables. Raised by: round 19 (designer).
- **Low – Explain the small markers.** The dot next to a file name in the Files panel, the ↕
  marker for `#v` (its tooltip covers the source) and disabled toolbar buttons have no
  explanation.
  - Proposal: short tooltips placed beside the marker, and "Not available inside math" on
    disabled buttons.
  - Raised by: the designer.
- **Low – Font warnings that say what to do.** "unknown font family: fira sans" (from
  `typslides`) does not say what to do.
  - Proposal: a hint to install the font or pick another in Document style.
  - Raised by: C.
- **Low – Body text size on slides.** `typslides` sets body text small next to the titles.
  - Proposal: a hint about `font-size` in Document style.
  - Raised by: A.
- **Low – Console noise.** "This page is no longer in the document" shows in the log whenever
  the deck loses pages; the old picture stays meanwhile, and nothing breaks.
  - Raised by: A and the designer.
