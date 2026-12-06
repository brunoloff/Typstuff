# LaTeX alongside Typst: the plan to parity

Status: phases 0 to 4 done (2026-12-05): M1, a LaTeX preview. PhiTeX is a submodule at `third_party/phitex`, on the
fork's `typstuff` branch (`brunoloff/PhiTeX`).

"Parity" means every feature in `docs/features.md` works for a LaTeX project as it does for a
Typst one. The exceptions are those that are about Typst itself, which get a LaTeX counterpart
instead: the Typst documentation link (LY-13) and `@preview` packages (CP-11).

## Ground rules

- **Branches.**
  - Work that does not need PhiTeX and changes no Typst behaviour may go on `main`, cut from
    `main` and merged into `latex` (as phase 1 did). This is mainly phase 2.
  - Everything else is on `latex`.
  - Merge `main` into `latex` at least once a week, and before each phase starts.
- **Licences.** The default build stays Typst-only and MIT. The `latex` cargo feature links
  PhiTeX (AGPL-3.0); a binary built with it is AGPL. Our own files stay MIT.
- **Every phase:**
  - ends with the Typst app unchanged and all suites green;
  - adds the new LaTeX behaviour to `docs/features.md` with tests;
  - for features that are now shared, runs the app tests over both a `.typ` and a `.tex` project
    (data-driven), not twice by hand.
- **Builds and tests:** `nice -n 19` with 6–10 jobs, one heavy job at a time, and the app suite
  once per phase.

## Done

### 0. The spike: PhiTeX in process
`engine/tests/engine/latex_spike.rs`, with `--features latex`.
- **Toolchain:** stable 1.96.1 builds it, with two one-line changes carried on the fork:
  - `deflate.rs`;
  - the `icu_segmenter` pin.
- **Build cost:** +2 min and 1.8 GB peak to build; +83 MB of staticlib.
- **Runtime:**
  - a cold build that makes the format takes 8–12 s;
  - a warm word edit takes 9–39 ms;
  - a new session with the format kept takes ~130 ms;
  - peak memory is ~0.9 GB.
- **Origins, diagnostics and panics** behave. It needs TeX Live with kpathsea.

### 1. The document backend seam (on `main` and `latex`)
- **The seam:** `src/document/` holds `DocumentWorld` and `CompiledDocument`. `Compiler` runs
  over them, and `project/backends` picks the engine from the main file. The UI no longer
  includes the engine's header.
- **On `latex` only:** `.tex` main files (any file with `\documentclass`) and the stand-in
  `UnavailableWorld`.

### 2. Language objects and capability flags (on `main` and `latex`)
- **`src/language/`:** one `Language` per kind of file (`languageFor`).
  - It answers how the file is edited: the comment marker, bracket pairs and completion triggers.
  - It answers what the document is: incremental feeding, the usual main file, and which files
    can be one (with the language's own extension).
  - It answers how the text is read: highlighting, the file's and the document's outline, prose,
    the human language, labels and their uses, and AI requests.
  - It explains the engine's diagnostics, and lists the features the file has.
- **The languages:**
  - `TypstLanguage` wraps today's code.
  - `PlainLanguage` (any other file) reads as before but is never the document.
  - On `latex`, `LatexLanguage` (`.tex`, `.sty`, `.cls`) is a stub: `%`, `{}[]$$`, `main.tex`
    with `\documentclass`, and no features or readings until phase 3. `.bib` stays plain.
- **Capability flags:**
  - per language (`Features`): `formatBar`, `cards`, `slides`, `pageTyping`, `labels`,
    `sectionMoves`;
  - per backend (`project::Capabilities`): `completion`, `definitions`, `labelReadings`,
    `jumpFromClick`.
  - QML reads them as `editor.language`, `Workspace.language` and `Workspace.languageOf(path)`.
- **The `.typ` checks are gone** from C++ and QML. The remaining `.typ` literals:
  - the languages and the Typst backend;
  - the text-suffix list;
  - Typst's own unknown-name hint;
  - the demo tour's file names in `Main.qml`;
  - the AI tool descriptions (phase 10).
- **Deferred:**
  - `mathLens` and `aiRequests` flags come with their first LaTeX consumer (phases 7 and 10).
  - Highlight tags are still Typst's (`typst::Highlight`); phase 3 gives them a neutral form.

### 3. A LaTeX syntax tree (`latex` only; MIT, no PhiTeX)
- **`engine/src/latex_syntax/`:** a lossless tree of byte ranges; its leaves in order are the
  text.
  - Commands take the `*`, `[…]` and `{…}` right after them (not after `\left` and its kin).
  - It reads groups, environments, verbatim-like environments (`verbatim`, `lstlisting`,
    `minted`, `comment`, …) and `\verb`/`\lstinline`/`\mintinline`.
  - Math is read in every delimiter (`$`, `$$`, `\(\)`, `\[\]`) and in the math
    environments. Inline math left open ends at a blank line.
  - `@` is a letter between `\makeatletter` and `\makeatother`, and in packages and classes.
  - Key=value lists are read too.
- **Readings** (`pt_latex_*`, wrapped in `src/latex/latex_syntax`):
  - colours;
  - the outline: sections, frames, captions, labels and includes;
  - label uses;
  - prose;
  - the document language: polyglossia, babel, the class options.

  `LatexLanguage` uses them all. The outline crosses `\input`, `\include` and `\subfile` from
  the main file's folder, ranked from the document's highest heading. Labels can be renamed, and
  their references found.
- **Not incremental:** it parses the whole text each time. A 1 MB document colours in ~56 ms,
  and every consumer passes the whole text anyway. Incremental reparsing can come if phase 5's
  carets need it.
- **The highlight tags are typstuff's own** (`HighlightTag` in Rust, `document::HighlightTag` in
  C++, `PT_TAG_*`). Typst's are mapped to them, and the UI no longer includes the engine's header
  at all.
- **The corpus** is `tests/latex/`: an article with biblatex, a beamer deck, a thesis in
  `\include`s, verbatim, minted, `\makeatletter` with a package, math, and XeLaTeX.
  - All but minted compiled with TeX Live (latexmk).
  - The XeLaTeX one was not checked on this laptop: TeX Live has no `xelatex` format here.
- **Left for later:**
  - the label-references strip opens from Typst's cursor inspection, so LaTeX gets it in phase
    6 (the references themselves are found now);
  - catcode changes made by packages are not followed (phase 11's semantic layer would).

### 4. The LaTeX engine: compile and preview → M1 (`latex` only)
- **The build option:** `-DTYPSTUFF_LATEX=ON` (off by default, so the default build stays Typst
  only and MIT) builds `engine/src/latex/` (the `latex` cargo feature) and `src/latex/latex_world`.
- **The world:** `LatexWorld` keeps the project's files in memory under a folder of their own and
  one PhiTeX session for the main file, each build an edit of the last.
  - **Packages:** TeX Live through kpathsea, with the project's files first. Without TeX Live,
    and with downloads allowed, Shelf's packs: fetched once, checked against the release's pack
    table, kept in `<data>/latex/shelf/`. Without either, it says what to do.
  - **Formats** are kept on disk in `<data>/latex/formats`; the records stay in memory.
  - **The engine:** pdfLaTeX, or XeLaTeX from `% !TEX program = xelatex`. XeLaTeX uses system
    and TeX Live fonts through a font index made once (fontconfig's list and TeX Live's OpenType
    and TrueType faces), and xdvipdfmx in process. It works here although TeX Live has no
    `xelatex` format: PhiTeX makes its own. LuaLaTeX and other programs say plainly that they
    are not supported.
- **What the app gets:**
  - the pages, drawn by phitex-render;
  - page hashes, so only changed pages are drawn again;
  - TeX's errors at their places in UTF-16, with help and context as hints;
  - the warnings later, once the typing pauses (`DocumentWorld::lateDiagnostics`);
  - a note while a slow build runs (`compileNote`, the status strip): the first build, or one
    after the preamble changed;
  - the PDF for export;
  - the history preview, a second session.
- **Errors on the pages:** carets come from PhiTeX's glyph origins: the place's glyph, or else
  the next one. Pages a build did not make again keep their last origins, shifted by the edits,
  as PhiTeX's viewer does. This is enough to place errors; phase 5 makes it the shared cursor.
- **Fixed in passing:** a project opened with a main file of another engine raced its first
  compile against the engine switch. The main file is now chosen before the first compile is
  asked for.
- **Timings** (this laptop, 2 threads):

  | | Time |
  |---|---|
  | First build that makes the pdfLaTeX format | ~7.5 s |
  | First build that makes the XeLaTeX format and font index | ~14 s |
  | A cold build once they are kept | 0.1–1.3 s (XeLaTeX 0.5 s) |
  | An edit | 7–250 ms (a beamer page break the slowest) |
- **Memory:**
  - a session takes about 180 MB, and the history preview's second session about as much (two
    sessions, the process ~600 MB);
  - making a format peaks near 1 GB, once per engine.
- **Deferred:**
  - **Absorbing edits into a running build.** Edits made while a build runs are queued and go
    into one build right after it, and the GUI never waits. Absorbing would only save that one
    build after a slow build.
  - **Pages streamed as they settle.**
  - **Filtering overfull and underfull boxes** (they come as warnings).
  - **An engine setting per project** (phase 12, ST-01).
  - **XeLaTeX over Shelf** (it says TeX Live is needed).
  - **A real Shelf download**, which needs the user's OK. It is tested with a release made in
    memory.

### 5. The shared cursor → M2 (`latex` only, but for the shared geometry)
- **Shared geometry:** `engine/src/page_geometry.rs` holds what only walks glyph boxes: the box
  nearest a point, lines, a selection's column and shape. Typst's `hit.rs` and `selection.rs`
  stand on it now, unchanged in what they answer.
- **LaTeX's pages** (`engine/src/latex/pages.rs`): glyph boxes from PhiTeX's `PageOrigins`, the
  ascent and descent estimated from the font size (PhiTeX gives no heights). Its own fallbacks:
  - a ligature split by its share of the bytes;
  - the space just typed after a word: a space on (CU-04);
  - a command, an argument that shows nothing, an empty line: faded at the next text of its
    paragraph, else after the text before it;
  - a macro's output (`synth`: a section's number, a running head) maps to its call, and a click
    on it is a place aside.
- **Only the pages that show a place** are searched (`pages_of_source`), else all: a caret takes
  about 25 µs, a selection over pages about 35 µs (PF-03/04).
- **The C interface:** `pt_latex_result_carets`, `pt_latex_result_selection` and
  `pt_latex_result_position_at`, as Typst's; the app's cursor code is the same for both.
- **Pages a build did not redraw** keep their last origins, shifted by the edits (phase 4), so
  carets and clicks work on them too.
- **Deferred:**
  - **Glyph heights** are estimated; a big operator's caret is not taller (CU-11's "tall for big
    operators"). PhiTeX's origins would need each glyph's height and depth.
  - **The syntax tree's math nodes** for carets inside math: the glyph edges are enough for the
    tests; arrows through math come with the math lens (phase 7).
  - **The first glyph of a figure or picture** for `pageAt`: the first caret's page stands in.
  - **`jumpFromClick`** (a click on a link) stays off; links come with the link card (phase 7).

### 6. The source editor for LaTeX (`latex` only)
- **Read from the syntax tree, not the engine:**
  - what is at a position (prose, math, verbatim, a comment; the command typed; the argument
    and what it names), `latex_syntax::context`;
  - what a text defines (`\newcommand`, `\def`, `\DeclareMathOperator`, `\newenvironment`,
    `\newtheorem`), `latex_syntax::definitions`;
  - a catalog of common commands and environments, `latex_syntax::catalog`.

  `src/latex/latex_ide` builds completions, definitions and label readings from them over the
  project's texts as they are now, on the GUI side. So LaTeX answers `completion`,
  `definitions` and `labelReadings` in the default build too, and never reads a text the
  compiler has not been given yet.
- **Completion** (SY-04–06, SY-11):
  - `\` opens the commands (math's only in math);
  - `\begin{` the environments, and choosing one writes its body and `\end`;
  - `{` and `,` an argument's labels, .bib keys or files.

  A `{` typed with its `}` asks between them.
- **Go to definition** (ED-20) for commands, environments, labels, .bib entries and files.
- **The label-references strip** (ED-22, deferred from phase 3) on `\label{…}` and `\ref{…}`,
  through `NavHelp.tokenAt`'s LaTeX tokens.
- **Labels' readings** (NV-15) from the syntax: "Section: Intro", "Figure: caption",
  "Equation", a theorem's name. They carry no numbers.
- **Editing:**
  - Enter continues `\item` and leaves the list past its `\end` (ED-07, `ListItems.js`);
  - `\(`/`\[` are typed in pairs: a backslash and a character make one unit in `bracketPairs`
    (ED-24);
  - sections move by `\section` and its kin, never past `\end{document}`, `\appendix` or the
    bibliography (ED-31, NV-20);
  - Shift+Enter types `\\`;
  - the mode (prose, math, raw) comes from LaTeX's reading, not Typst's parser.
- **Inserts** (`LatexInserts.js`, `latex::articleSetup`):
  - theorems with labels, a `\newtheorem` added where none is (ED-25);
  - amsthm's proof and numbered equations (ED-25);
  - `\cite{}` and `\ref{}` (ED-26);
  - a new entry's `\cite{key}`, and the bibliography added (BibTeX's, or biblatex's) (ED-27);
  - beamer's `\note{}` (ED-28);
  - an image as a figure, with graphicx loaded (PR-18).

  A LaTeX deck leaves out the new-slide inserts, which are Typst's.
- **Errors:**
  - "Missing $ inserted" is placed at the `$` left open (CP-19);
  - TeX's commonest errors and fontspec's missing font say what to do (CP-20, `ErrorHelp.js`).
- **The documentation link** (LY-13) is LaTeX's for a LaTeX document.
- **Already there from earlier phases:** `%` comments (ED-32), spelling (ED-29) and the
  default main file (PR-12).
- **Deferred:**
  - **The packages' own commands and environments** in completion, and package names in
    `\usepackage{` (phase 11's semantic layer).
  - **Numbers in labels' readings** ("Section 2"): they need the build's `.aux`.
  - **A preamble line for an insert goes only into the editor's file** when that file has
    `\begin{document}`. In a chapter's file the insert comes without it.
  - **The format bar** (phase 8), beamer's slide inserts (phase 9), the AI inserts (phase 10),
    and the pages' cursor inspection (phase 7) stay Typst's.

### 7. Editing on the pages, the math lens and the link card → M3 (`latex` only)
- **The cursor inspection on the pages** (deferred from phase 6):
  - `latex_syntax::around` reads, from the syntax tree, what surrounds a position: the math
    (its inside without its delimiters), the link (`\href`, `\url`, `\hyperref`), the commands
    and environments (innermost first) and the labelled environment with its `\label`.
  - `pt_latex_inspect` gives it in the shape of Typst's inspection, with the math and link
    besides.
  - `TypstEditor`'s readings (`inspect`, `linkAt`, the styles, `format`, now in
    `typst_editor_reading.cpp`) use it for a LaTeX file. Spacers and set rules are Typst's alone,
    and so are the format commands, except `link`.
  - The dock's path names LaTeX's commands and environments. They have no cards yet, so the
    cards and the table steps are gated by `cards`.
- **Typing on the pages:**
  - Enter makes a paragraph, an `\item`, or ends a table's row with ` \\`;
  - Shift+Enter types `\\`;
  - Backspace takes `---` and `--` whole, and Typst's `[]` and marker backspaces are left out;
  - sentences and block places know `\item`, the headings and `\begin`/`\end` lines;
  - `pageTyping` is on, for the pages' Move item up/down.
- **The math lens:**
  - `latex::Result::equationAt` comes from the syntax tree of the text as built.
  - `document::Equation` carries the formula's inner range, so the lens edits between any
    delimiters (`$`, `\(`, `\[`, `$$`, `\begin{equation}`…), which stay.
  - The lens colours as the file's language (`TypstColours.path`).
  - Its label field writes and removes `\label{…}`.
- **The link card:**
  - `latex::Result::linkAt` and the editor's `linkAt` read `\href`, `\url` and `\hyperref`.
  - The address is written in its braces, `%` and `#` escaped.
  - Removing a `\url` keeps its address as text.
  - Ctrl+Shift+K makes `\href{https://}{…}`, with hyperref loaded where it is missing.
- **No `mathLens` flag:** equations come from each build's result, and a language without math
  has none.
- **Deferred:**
  - **Dragging a paragraph by its margin handle** (PG-18) comes with the cards' marks
    (phase 8). Alt+Up/Down move it already.
  - **Clicking a drawing** (PG-20: TikZ, `\includegraphics`) needs where PhiTeX places images;
    its glyph origins have only text.
  - **Link regions from PhiTeX's PDF links:** not needed, because the card follows the cursor
    as Typst's does.
  - **`labelPlace`:** a `\hyperref`'s Go to falls back to the label's line.
  - **`LineMoves.depth`** reads `"` and `//` as Typst's when lines move.

### 8. The format bar, the cards, the dock and the style panel (`latex` only)
- **The format bar** is on for LaTeX (`formatBar`).
  - `latex_syntax::format` reads the styles at a place from the commands and environments
    around it, with the same `Styles` as Typst's.
  - It makes the edits:
    - inline: `\textbf`, `\emph`, `\underline`, `\sout`, `\hl`, `\texttt`,
      `\textsuperscript`, `\textsubscript`, `$…$`, `\[ … \]` and `\footnote{}`;
    - toggling off: the command around goes and its content stays, and at the content's end
      the cursor only steps past it;
    - paragraphs: `\section` and its kin, `itemize`/`enumerate` (made, taken off as
      paragraphs, or one made the other) and `quote`.
  - `pt_latex_format_*` give them through Typst's `PtStyles`/`PtEdit`, and `pt_edit_package`
    names a package the edit needs. ulem and soul are added to the preamble.
  - The toolbar's table is a `tabular`. Its link popover writes `\href`/`\url`, with
    hyperref loaded.
- **The style panel** (WG-09, `LatexStyle.qml`, `latex_syntax::preamble`) shows the
  preamble's settings: the class's options, geometry's, hyperref's setup, the `\setlength`s
  and font packages. Each value is edited where it is written, and options are added to a
  group's list. It no longer offers to write Typst's `#set` into a `.tex` file.
- **The cards** are on for LaTeX (`cards`) where they apply to LaTeX: the reference card on
  `\ref`, the citation card on `\cite` (its key; the page and form are Typst's), and the
  footnote card on `\footnote`, its text as written.
  - LaTeX's inspection gives its commands' arguments as items.
  - The dock opens these cards from their crumbs.
  - Typst's table steps stay Typst's.
- **Dragging a paragraph** (PG-18) works for LaTeX: the handle is gated by `pageTyping`, and
  the marks by `cards`.
- **Alt+Up/Down asks the language** (`LineMoves.js`, `BlockMoves.js`, `BlockPlaces.js`,
  `SectionMoves.js`). LaTeX's blocks are its braces and environments, its comments `%`, its
  items `\item`, its steps `\pause`. A heading's line stands alone and bounds the paragraph
  under it.
- **Fixed: the math lens's flaky redo** (`MathLens::test_undo_in_the_lens_is_the_documents`,
  phase 7's).
  - The cause: the lens reopened with the formula's inner range mapped from the last
    compile's positions on its own. So text typed right before the closing `$` since then fell
    outside it.
  - `PageCarets::equationAt` now maps only the ends, keeping the delimiters' lengths.
  - The lens test passes 8 of 8 runs (before: 2 failures in 7).
- **Deferred:**
  - **The call inspector for LaTeX's commands** (key=value options such as
    `\includegraphics[width=…]`): it needs each command's parameters, phase 11's package
    reading.
  - **The table strip over `tabular`** needs a LaTeX table model, as Tables.js is Typst's.
    So do the figure card, the generated card (ToC, bibliography), the spacer markers
    (`\vspace`…) and the label chip on headings.
  - **Clicking a drawing** (PG-20) moves to phase 12. PhiTeX's origins come from aligning
    the shipped glyphs with the source text (`origins.rs`), and images are not in that
    alignment. Placing them needs either PhiTeX to record where its image and picture nodes
    were read (a change to that alignment) or a heuristic over the renderer's marks (an
    image's box, the caption's text, the figure around it). Neither is small.

### 9. Beamer slides (`latex` only)
- **A LaTeX deck's slides are its beamer frames** (`BeamerText.js`, through `SlideText` with
  the file's language): `\begin{frame}` to `\end{frame}`, comments left out.
  - Their steps are `\pause` and the overlay commands with a specification (`\only`,
    `\uncover`, `\visible`, `\onslide`, `\alt`, `\alert`, `\item<…>`), including
    incremental `<+->`.
  - `slides` is on for LaTeX, so the slide commands, keys, map, counter, dock bar, outline menu
    and drag all work on frames.
- **New slides** write a frame (the steps one with `\item<n->`, the formula one with
  `\[ … \]`), after the cursor's frame. A frame's speaker note is `\note{}` before its
  `\end{frame}`, and the dock's notes button finds it.
- **The slide map** (beamer's only; Typst's slides keep theirs):
  - A step's mark goes on the slide's page for that step. Beamer lays a frame's hidden overlay
    text out on every step's page, so the first page showing it is the wrong one.
  - A slide whose text no page shows (beamer's title page, whose words are the preamble's)
    takes the pages between its neighbours'.
- **The outline:** an untitled frame reads "Untitled slide", and frames of one title in a row
  are numbered "Title (2/3)" (`text::numberRepeats`, now shared).
- **Wording:** the slide messages, the step marks' tips and the footnote hint say beamer or
  speak generally.
- **Deferred:**
  - **Reveal from step** (SL-07) for beamer: the dock's field is greyed. Writing
    `\uncover<n->{…}`, moving `\pause`s and `\item<n->` numbers is RevealEdits.js's job
    redone for LaTeX.
  - **The first words of each frame** in the outline (SL-05's detail for repeated titles).
  - **`\frame{…}`** (the command form) is not read as a slide, and a `verbatim` holding
    `\end{frame}` would end a frame early.
  - **`allowframebreaks`'s pages** count as a frame's steps.

### 10. The AI assistant for LaTeX (`latex` only)
- **The requests** are `\ai{…}` and `\aiconversation{…}`, their parts brace groups after the
  command (`text::latexAiCalls`). They are read as `typstuff.sty` reads them: spaces and a line
  break between groups, a blank line ending them; comments and definitions are no requests.
  - Answers and follow-ups are written as groups, their unpaired braces escaped
    (`latexAiPartText`).
  - `Language` gains `aiPartText` and `aiCallText`, so the assistant writes each file's own
    syntax.
- **`typstuff.sty`**, harmless elsewhere:
  - The app writes it beside the main file, where the project has none, when a request is first
    inserted, and adds `\usepackage{typstuff}`. It is the project's to keep: its macros take
    their parts and add nothing.
  - Its last line loads `typstuff-app.sty` where that exists. The host gives every build that
    file (a builtin after the project's files), and it draws the requests: a badge, light or
    bold once answered, the question set in no width for a click to find; a conversation under
    "You" and "AI".
  - Checked: the corpus article with `\ai{…}{…}{…}` and an `\aiconversation{…}{…}`, plus the
    project's `typstuff.sty`, compiles with TeX Live's `latexmk -pdf`, and the requests leave
    nothing ("Before after.").
- **Fixed in the LaTeX world:** a file added to the project after a build looked for it in vain
  (`\usepackage` of a package written after) was never found, since no read recorded it. A file
  new to the project now starts the session again (one cold build).
- **The prompt and tool descriptions** speak of the request's file's markup (Typst or LaTeX).
  **AiText.js** shows LaTeX's answers as Markdown. The AI card opens on `\ai` and
  `\aiconversation`, and the dock names them.
- **Deferred:** none beyond phase 12's.

### 12. The parity sweep, part 1: what phases 7–9 deferred (`latex` only)
- **The engine's integration tests are one binary** (`tests/engine/main.rs`, a module a file):
  each binary linked all of Typst and PhiTeX again. `latex_no_texlive.rs` stays apart, since it
  takes TeX Live off the process's `PATH`. With the dev profile's debug info cut, the target
  folder went from 30+ GB to about 5.
- **The call inspector** (WG-01) reads a static catalog (`latex_syntax/params.rs`):
  `\includegraphics`'s options, `\vspace`, `\hspace`, `\hypersetup` and `\geometry`. Options
  are the inspector's named items, written `key=value` in `[…]` (in `{…}` for the last two); a
  bare key (`clip`) is true. `\documentclass` and `\usepackage` stay the style panel's (WG-09).
- **A tabular model** (`LatexTables.js`) reads rows at `\\`, cells at `&` and `\multicolumn`
  spans into Tables.js's model, so the table strip's edits serve both languages. Rules between
  rows are kept; the header is a rule under the first row. Merging down is off: a row span needs
  the multirow package.
- **The figure card** (`LatexFigureCard.qml`): the `\includegraphics`'s file, its width as a
  share of the line, the placement, the label.
- **The generated parts' card** (WG-10), **the spacer markers** (WG-02) and **the label chip on
  headings** (WG-06, the `\label` right after the command). A heading command's crumb opens it.
- **Clicking a drawing** (PG-20): a click above the text nearest it, in a figure, goes to its
  `\includegraphics` or `tikzpicture`.
- **`\hyperref`'s Go to** lands on the labelled environment's start, or the heading before the
  `\label` (`Compiled::label_place`).
- **Beamer:** Reveal from step (`BeamerReveal.js`); the first words of frames in the outline;
  `\frame{…}`; a `verbatim` holding `\end{frame}`; `allowframebreaks` frames a slide a page. In
  a frame the dock shows the slide's tools (the innermost crumb with a card, in LaTeX).
- **Not done:** `\pause` lines are not moved by Reveal from step, as typslides' `#pause` lines
  are; a step after them is written as `\uncover<n->{…}`.

### 12. The parity sweep, part 2: Settings, starting out, box warnings (`latex` only)
- **Settings → LaTeX** (ST-01, shown in a build with LaTeX's engine): the engine of documents
  naming none (`LatexWorld`'s `default_program`, through `pt_latex_world_new`; a document's
  `% !TEX program` still wins), TeX Live's folder (put first on the `PATH` at start, where
  kpathsea and the programs PhiTeX runs look; what is found shown under it), Shelf's downloads
  without TeX Live (apart from Typst's package downloads now), and box warnings listed or not.
  `project::LatexOptions` carries the first three to each LaTeX world.
- **New project** (PR-01): Welcome's first card writes a starter (`project/starter.cpp`: a Typst
  document or a LaTeX article) into an empty folder and opens it.
- **New file** (PR-09): `.typ` or `.tex` beside the name, the document's by default.
- **Box warnings** (CP-14): TeX's overfull, underfull, tight and loose boxes
  (`document::isBoxWarning`) are counted, not listed, until Settings or the problems list's Show
  asks for them.

### 12. The parity sweep, part 3: the features' rows, both languages' tests, the corpus
- **`docs/features.md`:** every row says how it applies to LaTeX ("LaTeX: the same." where
  nothing differs).
- **Both languages' tests:** `tst_both_languages.qml` runs shared features over one document in
  Typst and in LaTeX, a row each. The LaTeX-only test files keep what only LaTeX has.
- **The corpus** (`tst_latex_corpus.qml`): every document but minted previews without errors, a
  click on its text puts the cursor there (in an `\include`d chapter too), and an edit builds
  again in 7–40 ms (first builds 0.1–8.6 s, the article's with biber the slowest).
- **Fixed on the way:** a beamer frame's text has an exact place only on its step pages, and the
  title page an approximate one; the cursor's caret and `caretAt` took the first (the title
  page's). Both now take where the text is drawn (`chosenCaret`, `drawnCarets`).
- **Fixed in the fork** (PhiTeX 17481dee2): a click inside a word in XeLaTeX landed a character
  or two off. PhiTeX gave a XeTeX native word one origin, every glyph the word's bytes. The word
  is still matched whole (PhiTeX's issue #47); after the match its bytes are split across its
  glyphs, each its source character's, where it reads left to right and has a glyph a character
  (`glyph_parts`); ligatures and right-to-left words keep the word's bytes.
- **Fixed on a branch from `main`** (`ai-permission-clicks`, merged here): `tst_ai` clicked a
  permission's Allow or Deny as soon as it showed, before its layouts placed it (a frame later,
  long under load); the click missed and the run waited for good. It now clicks once the button
  is placed, and checks the permission was answered.
- **Fixed on a branch from `main`** (`stale-marks`, merged here): the bracket pair's and the
  misspelt words' marks asked where positions of an older text were (a text made shorter,
  another project's file of the same name), QTextCursor's "out of range" warnings, and drew the
  other project's words. `TextPlaces.rectOf` gives no place for a position past the text's end;
  the pair and the words are dropped as the text changes and when a project opens.

### 12. The parity sweep, part 4: performance
- **Measured** (`tst_latex_performance`, a 330 KB article of 136 pages, and the corpus) and
  written into `features.md`'s guarantees: a keystroke reaches the pages in about 130 ms (an
  edit's build ~35 ms), a caret in 0.5 ms, a selection over pages in ~3 ms; the first build
  takes 36 s for the 136 pages, and a preamble edit builds everything again (~7 s).
- **Fixed:** a key on the page side held the interface thread 300 ms. Each reader (the cards,
  the dock, the lens, the link card, page typing) parsed the whole file again, of two texts in
  turn (the typed one and the built one). `latex_syntax::cache` keeps the last two texts'
  trees: 60 ms now (Typst's: about 40).

### 12. The parity sweep, part 5: the licence
- **The licence files:** `LICENSE-AGPL-3.0` (PhiTeX's AGPL) beside `LICENSE` (MIT, our own files);
  the README and `docs/BUILDING.md` say which applies when, and recommend TeX Live, with Shelf as
  the fallback.
- **The About box** (LY-12): a build with LaTeX's engine says it is AGPL-3.0 as a whole and links
  its source at the commit it was built from (`report::sourceUrl`).
- **Packaging:** the `release` preset is the `linux` one with `TYPSTUFF_LATEX` and
  `TYPSTUFF_RELEASE_BUILD`, and `deploy/linux/package.sh release` packages it. The release
  workflow checks PhiTeX out with the submodules, builds that preset, checks the licences are in
  the AppDir, and opens a one-page `main.tex` with the AppImage, from the runner's
  `texlive-latex-base`: PhiTeX must leave its pdfLaTeX format in the data folder. The licences
  (`LICENSE`, and with LaTeX `LICENSE-AGPL-3.0` and PhiTeX's as `LICENSE-PhiTeX`) are installed in
  `share/doc/typstuff`. The release notes recommend TeX Live and give the source: the tag's tree,
  and PhiTeX at the submodule's commit, which GitHub's archives leave out.

## To do

The milestones a user would notice are **M1** (a LaTeX preview, after phase 4), **M2** (the shared
cursor, after 5), **M3** (everyday editing at Typst's level, after 7), and **M4** (parity, after 12).

### 11. The engine's semantic layer (size M)
After each build, our fork of PhiTeX reports which source ranges became:
- typeset text;
- math;
- verbatim;
- code with no output;

along with the control sequences that are defined and where each was defined.
- **Highlighting** gets these as corrections on top of the instant layer, the way LSP editors put
  semantic tokens over a grammar. Catcode changes and verbatim set up by a package are then
  coloured correctly.
- **Spelling** becomes exact: only text that was typeset is checked.
- **Completion** offers the commands and environments of the packages actually loaded, with
  their argument counts.
- **What a reference reads** (SY-08) comes from the resolved `\ref`/`\cite` values.
- **The upstream question:** the reporting goes on the fork's `typstuff` branch. Offer it
  upstream if PhiTeX's authors want it.

### 12. The parity sweep (size M) → **M4**
- **`docs/features.md`:** every row says how it applies to LaTeX. Rows that differ get their
  own LaTeX line.
- **The app tests:** every shared feature's tests run over both languages.
- **The LaTeX corpus:** a handful of real documents (an article with biblatex, a beamer deck, a
  thesis split into `\include` files, an XeLaTeX document with system fonts) as fixtures.
  - All of them preview.
  - Clicks map back to the source.
  - Typing stays within the PF budgets.
- **Performance** (PF-01–06): measure on this laptop with the corpus, and set LaTeX's numbers
  in the guarantees (a preamble edit is the known exception).
- **Packaging** (with the packaging session's files untouched until agreed):
  - the `latex` build is the release build;
  - the About box and the licence files state the AGPL and point to the source;
  - TeX Live is a recommended dependency, with Shelf as the fallback.
- **Settings** (ST-01): an "Engine" choice (pdfLaTeX/XeLaTeX), the TeX Live path, and Shelf
  downloads.
- **Welcome and new project** (PR-01, PR-09): a new file offers `.tex`, and a new project offers
  an article.
- **Deferred to here from phases 7 and 8** (phase 11 is postponed, so these cannot wait for it):
  - **The call inspector for LaTeX** (WG-01), from a static catalog of common commands'
    parameters: `\includegraphics`, `\documentclass`, `\usepackage`, `geometry`, `hyperref`,
    the `figure`/`table` placement, and the like.
  - **A LaTeX table model**, and on it the table strip (WG-03), the figure card (WG-07), the
    generated parts' card (WG-10: ToC, bibliography), the spacer markers (WG-02: `\vspace` and
    its kin) and the label chip on headings (WG-06).
  - **Clicking a drawing** (PG-20) by the heuristic route: an image's or picture's box from the
    renderer's marks, the text nearest it (its caption), and the figure around that text's
    place, whose `\includegraphics` or `tikzpicture` the cursor goes to.
  - **`\hyperref`'s Go to** landing on what the label marks (`labelPlace` for LaTeX), not the
    label's line.
- **Deferred to here from phase 9** (beamer):
  - **Reveal from step** (SL-07): `\uncover<n->{…}` written and taken off, `\pause`s moved,
    `\item<n->` renumbered (RevealEdits.js redone for LaTeX).
  - **The first words of frames of one title** in the outline (SL-05's detail).
  - **`\frame{…}`**, the command form, read as a slide.
  - **A `verbatim` holding `\end{frame}`**, which ends a frame early as frames are read now.
  - **`allowframebreaks`**, whose pages count as a frame's steps.

## Decisions (2026-12-05)
1. **Packages:** TeX Live when it is installed; Shelf is the fallback, under the download setting.
2. **The default engine** for new projects is pdfLaTeX. Existing projects follow
   `% !TEX program`.
3. **Release:** only the AGPL `latex` build is released. The Typst-only default build stays for
   development and tests.
4. **Phase 11 is postponed.** It is not part of reaching parity for now; phase 12 runs without it
   (completion uses the static list, spelling the syntax tree's prose ranges, and SY-08 what the
   syntax tree can tell).
