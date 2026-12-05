# LaTeX alongside Typst: refactor plan

Status: phase 0 done (branch `latex`). PhiTeX is a submodule at `third_party/phitex`, on the fork's `typstuff` branch.

## What the survey found

- **The compile and preview path already has a narrow waist.** In `src/typst/`, `World` and
  `Result` (`typst_world.hpp`) are the only types `Compiler`, `PageSource`, `PageImages`,
  `PageModel`, `PageCarets` and `Workspace::takeResult` depend on. The ~2.2k lines of QML that
  map clicks and carets all go through `Workspace.carets` (`PageCarets`).
- **Typst leaks into neutral code in a few places:**
  - `Project` owns a `typst::Compiler`.
  - `Project::feed` uses `isTypstSource`.
  - `spell_check.cpp` calls `typst::proseOf`.
  - `publish.cpp` uses the Typst outline.
  - ~15 `endsWith(".typ")` checks in C++ and QML.
  - `chooseMainFile` / `setMainFile` accept only `.typ`.
- **Markup-writing UI is large and Typst-only:** ~5.5k lines of QML/JS, about 45 files. It
  covers the cards, format bar, tables, style panel, slides and reveal, and the math lens.
- **PhiTeX (`phitex-live`)** gives a session with whole-text edits diffed per paragraph, about
  50 ms per word edit, and PDF output (pdfTeX, or XeTeX through xdvipdfmx). Its diagnostics carry
  byte ranges. Its per-glyph origins hold the page, baseline x/y, width, font size and source
  byte range, with no glyph height. It answers `nearest(page,x,y)`, `glyphs_of(file,lo,hi)` and
  `pages_of_source`.
- **PhiTeX has no path to page images without a PDF.** `phitex-render` rasterises the PDF
  (hayro).
- **PhiTeX's toolchain:** it pins nightly-2026-08-08, but uses no `#![feature]`, so stable
  1.96.1 probably builds it. This is unverified.

## Integration choice

**Recommended: in process, inside the existing engine crate, behind a cargo feature `latex`.**

- **One Rust staticlib.** Two staticlibs would carry two copies of Rust's std, so the engine
  crate itself depends on the PhiTeX crates when the feature is on.
- **The default build stays Typst-only and MIT.** The `latex` build is AGPL as a whole binary;
  our source files stay MIT.
- **Direct access to the origins arrays,** so `hit`, `caret` and `selection` logic can run in
  Rust on LaTeX glyphs, as it does for Typst.
- **The cost:** PhiTeX's memory, its global panic hook, and names it interns and never frees,
  all in the app's process. Check the link time and peak memory on this laptop in phase 0.

Fallback if phase 0 fails (toolchain or memory): run `phitex watch --lsp` as a child process.
Edits go over LSP. Pages and origins come from its viewer WebSocket. The caret logic moves to
C++.

## Phases

Each phase leaves the Typst app working and its tests green. Merge `main` into `latex` often.
Phase 1 is behaviour-neutral, so it could also land on `main` to keep the branches close.

### 0. Prove the bridge (spike, ~1 day)
- Add the PhiTeX crates as path dependencies of `engine/` under `features = ["latex"]`.
- Build with 1.96.1 under `nice -n 19 -j8`. Record the build time and peak memory.
- A Rust test opens a `Session` on a small `.tex`, edits a word, rebuilds, and reads the PDF,
  the diagnostics and the origins for one glyph.
- Implement `Host`, `Store` and `Sink` by adapting the CLI's version (`cli/src/session.rs`).
  Decide between a TeX Live install and on-demand package downloads.

**Done (2026-12-05): in process works.** `engine/tests/latex_spike.rs`, `--features latex`.
- **Toolchain:** stable 1.96.1 builds PhiTeX after two one-line changes, carried on the fork's
  `typstuff` branch (`brunoloff/PhiTeX`).
  - `deflate.rs` used a newer std impl.
  - The exact `icu_segmenter =2.1.0` pin clashed with Typst's `^2.2`. It only matters to
    XeTeX's locale line breaks.
- **The shared `Cargo.lock`:** it resolves optional dependencies too. The default build's rayon
  went from 1.12 to 1.10, and `read-fonts`/`skrifa` are duplicated.
- **Build (release, -j8, nice):** default cold 2m23s, peak 1.6 GB, staticlib 199 MB. With
  `latex`: +2m03s, peak 1.8 GB, staticlib 282 MB once PhiTeX is referenced.
- **Runtime (pdflatex, 4 threads):**
  - Cold build, making the format from `latex.ini`: 8–12 s.
  - Warm word edit: 9–39 ms.
  - A new session with the format kept in the `Store`: ~130 ms, so the app's store must keep
    formats on disk.
  - Peak RSS ~0.9 GB, mostly the format build.
- **Correctness:** the edit shifts the origins correctly. A clean document has no diagnostics.
  Errors come with lines and byte ranges.
- **Needs:** TeX Live with kpathsea (`tex` on PATH); PhiTeX makes its own format.
- **Panics and globals:**
  - The panic hook is opt-in (`capture_panics`), and builds run under `catch_unwind`, which our
    `panic = "unwind"` supports.
  - Interned names and format state are process-global.

### 1. Abstract the document backend (C++, no behaviour change)

**Done (2026-12-05).**
- The seam is on branch `backend-seam` (cut from `main`, merged into `latex`), so that `main`
  can take it too: `src/document/`, `typst::Result`/`World` implementing it, the backend chosen
  in `project/backends`, and `isIncrementalSource`.
- `.tex` main files and the LaTeX stand-in world (`UnavailableWorld`) are on `latex` only: on
  `main` they would change behaviour.
- **Capability flags are deferred to phase 2.** Optional calls return nothing by default. The
  flags come with the `Language` object, where QML first reads them.
- `World` → an abstract `DocumentWorld`; `Result` → `CompiledDocument`.
  - Required: `pages`, `render`, `diagnostics`, `positionAt`, `carets`, `selection`, `pageAt`,
    `sourceText`.
  - Optional, returning empty when unsupported: `equationAt`, `linkAt`, `labelPlace`, `marked`,
    `complete`, `definition`, `labels`, `jumpFromClick`.
- Add capability flags so QML can hide what a backend lacks.
- `Compiler` is templated on, or holds, a `DocumentWorld`. `Project` gets a backend factory,
  chosen from the main file's extension.
- `isTypstSource` → `isIncrementalSource(path)`.
- `chooseMainFile` / `setMainFile` accept `.tex` (a main file is one with `\documentclass`).
- Remove `typstuff_typst.h` from UI code (`workspace_labels.cpp`).

### 2. Per-file language services
A `Language` object chosen by extension (`LanguageFor(path)`) bundles:
- the highlighter;
- the comment marker (`//` / `%`);
- the outline (`=` headings / `\section` etc.);
- prose ranges and the document language (`set text(lang:)` / babel or polyglossia);
- the label syntax (`<x>`/`@x` vs `\label`/`\ref`/`\cite`);
- completion triggers;
- diagnostic post-processing;
- the AI-request syntax.

Expose it to QML as `editor.language` plus capabilities. Replace the `.typ` checks with these.

### 3. The LaTeX backend in the engine (`engine/src/latex/`, FFI `pt_latex_*` or a shared `pt_doc_*`)
- **Session per project:** our UTF-16 range edits become `EditSender::send_edit` with a prefix
  and suffix hint. Other files go through `set_buffer`.
- **Pages:** PDF → RGBA with phitex-render/hayro, premultiplied for `PtImage`. Page hashes come
  from `Report.page_hashes`.
- **Diagnostics:** byte ranges → UTF-16. Warnings arrive later (`diagnostics_now`).
- **Geometry:** build `GlyphBox`es from `PageOrigins`, estimating ascent and descent from the
  font size. Then split `hit.rs`, `caret.rs` and `selection.rs` into a part that only walks
  glyph boxes (shared) and the Typst syntax fallbacks (Typst only). LaTeX gets its own
  fallbacks: a line with no glyph, math, `pages_of_source`.

### 4. LaTeX editor features (first pass)
- Highlighting and `%` comments.
- `\ref`/`\cite`/`\label` completion: reuse `text/bibtex`.
- The outline from sectioning commands.
- Spelling: skip commands and math.
- The error-help texts.
- The AI prompt and tool descriptions, parameterised by language.

### 5. Left Typst-only at first (hidden for `.tex`)
- The format bar.
- Cards: parameters, figures, references, citations, footnotes.
- Tables, the style panel and spacers.
- Slides and reveal.
- The math lens.
- `#ai` requests, until a LaTeX syntax is chosen (e.g. `\ai{…}`).

Each can come back later as a LaTeX implementation behind the same capability flags.

## Open questions
1. In process (AGPL `latex` build) vs a separate process: phase 0 decides, unless you prefer
   one now.
2. TeX Live required, or PhiTeX's on-demand package downloads?
3. pdfTeX or XeTeX by default? XeTeX handles system fonts and Unicode, but its output goes
   through xdvipdfmx.
4. Should phase 1 land on `main`?
