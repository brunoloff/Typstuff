# PeerType — suggestions from testing

Ideas for improvements that came out of testing PeerType on a real slide deck (a talk made
with `typslides`). They are not bugs, or not only bugs; the bugs those rounds found are fixed.
Each entry says who raised it, why it matters and a concrete proposal.

Status: recorded 2026-12-01, from four testers working in parallel:
- an experienced interface designer reviewing the whole interface;
- three end users:
  - A, who writes in the source, keyboard first;
  - B, a PowerPoint user who edits on the pages;
  - C, who restructures the deck.

Priority: **High** gets in the way of everyday work; **Medium** is a clear improvement;
**Low** is polish.

## Finding and moving around

- **High – Find in the file, and replace.** Ctrl+F opens the project-wide search panel. There is
  no find bar in the editor and no replace (Ctrl+H).
  - Proposal: Ctrl+F opens an in-file find bar over the source, with replace, Enter and
    Shift+Enter to step, and matches highlighted on the pages too. The project search moves to
    Ctrl+Shift+F.
  - Raised by: A and the designer.
- **Medium – Text in the command palette.** Ctrl+K finds commands, files and headings, but not
  text: typing "Second point" finds nothing.
  - Proposal: a "Search for '…'" entry at the end of the list, opening the search with that
    text.
  - Raised by: round 10.
- **Medium – Go to a slide.** On the pages there is no quick way to a given slide.
  - Proposal: a "Go to slide N" box (Ctrl+G on the pages), and a strip of slide thumbnails in
    single-page view.
  - Raised by: B.
- **Low – Left and Right in menus.** In an open menu, Left and Right do not move to the
  neighbouring menu, as they do in most applications.
  - Raised by: the designer.

## Slides, steps and the outline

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

## Editing on the pages

- **Medium – The same structural keys on both sides.** Alt+Up and Alt+Down move lines in the
  source; on the pages they step through the dock.
  - Proposal: on the pages, Alt+Up and Alt+Down move the list item or paragraph, as in the
    source. The dock's steps would move to Alt+Left and Alt+Right.
  - Raised by: the designer.
- **Medium – A context menu that knows the pages.** Right-click on the pages offers only
  Cut, Copy, Paste, Select all and AI.
  - Proposal: add Show in source, Move item up or down, and, in a slide, Duplicate slide.
  - Raised by: B and the designer.
- **Medium – Parameters only while typing arguments.** The parameter card shows whenever the
  cursor rests in a call. Near the bottom of the view it opens above the line and covers the
  code being read.
  - Proposal: show it while typing arguments (after "(" or ","), as VS Code does, and on
    Ctrl+Shift+Space.
  - Raised by: C and round 10.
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
- **Low – Clicking a drawing.** A click on a `cetz` drawing goes to the text drawn with it in
  `figures.typ`, as Typst's own preview does. Typst does not record which call in
  `main.typ` drew the shapes.
  - Proposal: on a drawing, also offer "Go to the call that drew this" when a single call in
    the current file encloses the drawing on the page.
  - Raised by: round 8.

## Saving and history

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
- **Low – The exported PDF in the Files panel.** A PDF exported into the project appears in
  the Files panel only after the project is opened again. Listing it at once would make it
  part of the project's files, shared in a session, which a 3.6 MB export should not be.
  - Proposal: show exported files in the Files panel, greyed, as "not part of the project".
  - Raised by: C.

## Layout and look

- **Medium – A steady dock.** Switching between the source and the pages adds or removes the
  dock's tool, which resizes the pages. The bar at its bottom (path, page arrows, zoom) now
  stays put.
  - Proposal: also keep the tool area's height while the pages are active, or collapse it to
    the bar instead of removing it.
  - Raised by: the designer.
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
