A collaborative editor for [Typst](https://typst.app) and LaTeX documents: people edit the same project
live, peer to peer, each compiling it on their own computer, while the project stays an
ordinary git repository of plain text files.

## New in 0.2.0

- LaTeX: new projects can be a LaTeX article, and `.tex` projects open with everything Typst
  ones have: live pages, editing on the pages, the cursor and clicks between source and pages,
  colouring, completion, the outline, the formatting toolbar, cards, the style panel, beamer
  slides and AI requests. pdfLaTeX is the default; XeLaTeX is in Settings → LaTeX.
- AI requests ask before acting and can propose edits, shown as badges on the pages and answered
  in the dock; choose Claude Code's model (Sonnet by default).
- Ctrl+/ comments lines out and back in.
- Scrolling: the speed setting now works with every wheel (also on Wayland), and a new
  "Smooth scrolling" setting glides instead of jumping.
- Bug reports: record, describe and keep what went wrong.
- Many fixes from testing articles and slides.

## 0.1.1

- The AppImage updates itself: when a newer release is out, the welcome screen (and Help →
  About) offers to update. It downloads the new AppImage, checks it, puts it beside the old
  one, points your launcher at it and restarts into it.
- The version is shown on the welcome screen and in About.

## 0.1.0

The first release. It includes:

- A source editor with Typst colouring and completion, and live pages, recompiled as you type
  and redrawn only where they changed.
- Editing on the pages as in a word processor: the cursor, selections, the keys and the mouse
  work there too, with small cards for equations, links, references, citations, figures,
  tables, footnotes, labels and the settings of any function call.
- A formatting toolbar, an outline, project search, a command palette (Ctrl+K), and a file tree.
- Live sessions with others (Share), their cursors and selections in their colours, and one
  commit per author when the session's text is pushed; history with diffs and previews.
- Three layouts: side by side, one side at a time, or the pages in a window of their own.

Linux only for now, as an AppImage: download it, make it executable
(`chmod +x typstuff-@VERSION@-x86_64.AppImage`) and run it. Later versions arrive through the
app itself.

For LaTeX documents, install TeX Live (`texlive`, or `texlive-full` for everything). Without
it, pdfLaTeX documents fetch the packages they need from Shelf; XeLaTeX needs TeX Live.

## Licence and source

The AppImage includes LaTeX's engine, PhiTeX, and so is licensed as a whole under the GNU Affero
General Public License 3.0 (typstuff's own files are MIT; the licences are in the AppImage's
`usr/share/doc/typstuff`). Its source is [this tag's tree](https://github.com/brunoloff/Typstuff/tree/v@VERSION@)
with PhiTeX at [@PHITEX@](https://github.com/brunoloff/PhiTeX/tree/@PHITEX@), the fork's
`typstuff` branch: GitHub's source archives below leave that submodule out.
