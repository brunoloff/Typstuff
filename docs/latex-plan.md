# LaTeX alongside Typst: the plan to parity

Status: phases 0 to 3 done (2026-12-05). PhiTeX is a submodule at `third_party/phitex`, on the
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
`engine/tests/latex_spike.rs`, with `--features latex`.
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

## To do

The milestones a user would notice are **M1** (a LaTeX preview, after phase 4), **M2** (the shared
cursor, after 5), **M3** (everyday editing at Typst's level, after 7), and **M4** (parity, after 12).

### 4. The LaTeX engine: compile and preview (size L) → **M1**
`engine/src/latex/` behind the `latex` feature implements `DocumentWorld`/`CompiledDocument`
for PhiTeX's `Session`. Its FFI is a parallel `pt_latex_*` set, or the shared `pt_doc_*` set
where the shapes are equal.
- **Edits** (CP-01, CP-09, PF-01/02/06): our UTF-16 range edits become `EditSender::send_edit`
  with a prefix and suffix hint. Typing goes into a running build (`absorb`). Other files go
  through `set_buffer`, and binaries through the `Host`.
- **Pages** (CP-03–07, CP-17):
  - PDF → RGBA with phitex-render, premultiplied;
  - page hashes come from `Report.page_hashes`, so only changed pages are redrawn;
  - visible pages are drawn first;
  - streamed pages are drawn as they settle.
- **Diagnostics** (CP-14/15/18, CP-20/21):
  - byte ranges → UTF-16;
  - TeX's context and help become hints;
  - warnings that arrive late (`diagnostics_now`) update the problems list without a recompile;
  - overfull/underfull boxes are warnings that can be filtered.
- **Host, Store and Sink:**
  - the format and caches are kept in the app's data folder, keyed by the engine version and
    the TeX Live tree, so a start takes ~130 ms, not 10 s;
  - output files stay in memory.
- **Packages and fonts** (CP-10/11):
  - TeX Live through kpathsea when it is installed;
  - otherwise PhiTeX's Shelf, under the existing download setting;
  - for XeTeX, system fonts through fontconfig.
- **The engine per project:** pdfLaTeX or XeLaTeX. It is read from `% !TEX program = …` as
  other editors do, else from a project setting, else pdfLaTeX. LuaLaTeX is unsupported until
  PhiTeX has it; say so plainly.
- **Bibliographies and indexes** (CP-12): PhiTeX runs BibTeX, biber and makeindex inside the
  build.
- **Several files** (CP-13, PR-23): `\input`, `\include` and `\subfile`. Ctrl+Enter compiles the
  file at hand.
- **Export PDF** (PR-19): the build's own PDF.
- **History preview** (HI-06/07): a second session for the past commit, sharing the format store.
  Check its memory.
- **Slow rebuilds:** a preamble edit means a full build of several seconds. The status (CP-02)
  says so, and the old pages stay (CP-03).
- **Done when:** a real paper (the corpus) previews live, with errors in the source and on the
  pages, and no click-to-source yet.

### 5. The shared cursor (size L) → **M2**
- **Geometry:** `GlyphBox`es come from PhiTeX's `PageOrigins`, with the ascent and descent
  estimated from the font size and font metrics. The aside flag covers headers, footers, the ToC
  and running heads. `synth` glyphs, those a macro produced, map to the macro call.
- **Shared code:** split `hit.rs`, `caret.rs` and `selection.rs` into a part that walks only
  glyph boxes (shared) and Typst's syntax fallbacks. LaTeX gets its own fallbacks:
  - empty lines;
  - commands with no output;
  - a cursor inside an argument;
  - `pages_of_source` for code;
  - the first glyph of a figure or picture (as `page_at` does for Typst).
- **Features:**
  - click → source and Ctrl+click (CU-06/07);
  - carets and selections on the pages (CU-02, CU-10);
  - code positions and trailing space (CU-03/04);
  - following the cursor and revealing it (CU-08/09);
  - stale pages and typing ahead (CU-12/13);
  - other people's cursors on the pages (RC-02).
- **Math carets** (CU-11): positions inside math, from the glyphs plus the syntax tree's math
  nodes.
- **Done when:** the CU and PF-03/04 tests pass over a `.tex` project.

### 6. The source editor for LaTeX (size L)
- **Basics:**
  - `%` comments (ED-32);
  - bracket pairs `{}`, `[]`, `$$` and `\(\)` (ED-24);
  - Enter in a list continues with `\item` (ED-07);
  - moving sections (ED-31, NV-20).
- **Completion** (SY-04–06, SY-11):
  - commands and environments from a static base list, and later from the packages actually
    loaded (phase 11);
  - `\begin{` and `\end{` paired;
  - `\ref{`, `\cite{` and their kin, from labels and the `.bib` files;
  - placeholders (SY-05, ED-30).
- **Navigation:**
  - go to definition (ED-20): `\newcommand`/`\def`/`\DeclareMathOperator`, labels, `\input`
    files, bib entries;
  - a label's references (ED-22);
  - what a label marks (NV-15), and the section in the top bar (NV-16).
- **Inserts:**
  - an article's parts (ED-25): `\documentclass`, `amsthm` theorem environments, a bibliography;
  - citations and references (ED-26);
  - a new bib entry, which adds `\addbibresource` or `\bibliography` if missing (ED-27);
  - an imported image becomes `\includegraphics` in a `figure` (PR-18);
  - beamer's `\note` (ED-28).
- **Errors:**
  - a stray `$` (CP-19) from the syntax tree;
  - error help (`ErrorHelp.js`/`ErrorSteps.js`) for the common TeX errors: undefined control
    sequence, missing `$`, runaway argument, missing file;
  - font warnings say what to do (CP-20).
- **Spelling** (ED-29): prose ranges from the syntax tree, skipping arguments that aren't prose
  (`\label`, `\ref`, `\cite`, `\usepackage`, the key=value lists).
- **Documentation** (LY-13): a LaTeX documentation link, shown by language.
- **Default main file** (PR-12): `main.tex`.

### 7. Editing on the pages, the math lens and the link card (size L) → **M3**
- **Typing on the pages** (PG-01–20): the page edits go to the source through the shared cursor.
  The per-language parts are:
  - Enter: a blank line, or `\\` inside a tabular;
  - Shift+Enter: `\\`;
  - a sentence and a paragraph by the syntax tree;
  - dragging a paragraph;
  - clicking a drawing: TikZ or `\includegraphics`.
- **The math lens** (ML-01–13):
  - equations come from the syntax tree's math nodes (`equationAt`);
  - the page region comes from the glyphs;
  - the lens edits the source between the delimiters, which stay (ML-09);
  - display math covers `\[…\]`, `equation`, `align` and the rest of that family;
  - the lens's colouring uses the LaTeX highlighter.
- **The link card** (LK-01–07): `\href` and `\url` from the syntax tree; the regions come from
  PhiTeX's PDF links (`phitex-render` `links()`). A new link on the pages inserts `\href`, and
  `hyperref` if it is missing.

### 8. The format bar, the cards and the dock (size L)
Each is the Typst feature's UI over a LaTeX implementation of the same engine calls (`stylesAt`,
`formatEdit`, `inspect`), built on the syntax tree.
- **The format bar** (FM-01–17):
  - paragraph styles: `\section`… and `quote`;
  - inline styles: `\textbf`, `\emph`, `\texttt`, `\underline`, and more;
  - lists: `itemize` and `enumerate`;
  - math, links, footnotes, references and figures;
  - tables: `tabular`, adding `booktabs` if wanted;
  - toggling off, lit buttons, and why a button is greyed;
  - packages are added to the preamble when a style needs one.
- **The cards and the dock** (WG-01–15, PD-01–08):
  - the call inspector: a command's or environment's arguments, and key=value lists such as
    `\includegraphics[width=…]`;
  - spacers: `\vspace`/`\hspace`/`\smallskip`…;
  - the table strip over `tabular`, `tabularx` and `longtable`;
  - the reference, citation, label, figure and footnote cards;
  - the generated card: ToC, bibliography, index;
  - the path to the cursor: the environments and commands around it.
- **The style panel** (WG-09, WG-14): the preamble's settings, LaTeX's counterpart of set rules:
  - the class options;
  - `geometry`;
  - the font size and font packages;
  - `\setlength`;
  - `hyperref` setup.

  It reads and writes the preamble only.

### 9. Beamer slides (size M)
SL-01–08 for `beamer`:
- `frame` environments and `\frametitle`;
- overlays (`\pause`, `\only`/`\uncover`/`\onslide<…>`, `<n->` on `\item`);
- slide and step counts;
- new slides and rearranging them from the outline;
- steps you can see;
- footnotes on animated slides.

Like the Typst decks, the slide commands go in the edit menu.

### 10. The AI assistant for LaTeX (size M)
- **`\ai{…}` and `\aiconversation{…}` requests** (AI-01–12): a `typstuff.sty` is given to every
  build through the `Host` as a virtual file. It draws the request badges, as the Typst AI
  library does, and adds nothing when the file is compiled elsewhere: the macros swallow their
  argument.
- **Parsing:** `text/ai_calls` gets a LaTeX parser.
- **The prompt and tool descriptions** are per language.
- **AiText.js** converts LaTeX to Markdown.
- **Proposed edits** and the rest of the AI plumbing are already neutral.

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

## Decisions (2026-12-05)
1. **Packages:** TeX Live when it is installed; Shelf is the fallback, under the download setting.
2. **The default engine** for new projects is pdfLaTeX. Existing projects follow
   `% !TEX program`.
3. **Release:** only the AGPL `latex` build is released. The Typst-only default build stays for
   development and tests.
4. **Phase 11 is postponed.** It is not part of reaching parity for now; phase 12 runs without it
   (completion uses the static list, spelling the syntax tree's prose ranges, and SY-08 what the
   syntax tree can tell).
