# typstuff

A peer-to-peer collaborative editor for [Typst](https://typst.app) projects, built with Qt.
People edit the same project live, each compiling it on their own computer, while the project
stays an ordinary git repository of plain text files. Formerly PeerType: it takes over
PeerType's data folder, and a project's `.peertype/` folder when it opens the project.

Status: early development (0.1.0). See [the design](docs/design.md) for how it works and what is
planned.

typstuff's own files are licensed under the MIT License; see [LICENSE](LICENSE). The released
app is built with LaTeX's engine, PhiTeX (`third_party/phitex`, AGPL-3.0-only), and so is
licensed as a whole under the GNU Affero General Public License 3.0; see
[LICENSE-AGPL-3.0](LICENSE-AGPL-3.0). Its About box links to the source of the commit it was
built from. A build without LaTeX (`-DTYPSTUFF_LATEX=OFF`, the default) is MIT. Typst
(Apache-2.0) and the other dependencies keep their own licenses.

For LaTeX documents, install TeX Live (`texlive` on most systems; Settings → LaTeX takes its
folder when it is not on the `PATH`). Without it, pdfLaTeX documents still build from packages
downloaded from Shelf (PhiTeX's TeX Live in packs) as they need them; XeLaTeX needs TeX Live.

## Build

[Building typstuff](docs/BUILDING.md) covers it in full. In short, on Linux:

```sh
tools/setup.sh
cmake --workflow --preset deps
cmake --workflow --preset linux
build/linux/bin/typstuff path/to/project
```

## Using it

The highlights are below; [the feature list](docs/features.md) has everything, for testing.

- **Open a folder** (Ctrl+O), usually a git checkout. Its last commit is where the session text
  starts; uncommitted changes in the working tree count as yours.
- **Edit and preview.** Pages are recompiled as you type and redrawn only where they changed.
  Ctrl+Space completes.
- **Cursors and selections on the pages.** Yours, and those of the people in the session, are
  drawn on the pages where their text is, each in its person's colour. In the editor, other
  people's cursors and selections show in their colours too.
- **Editing on the pages.** Your cursor is the same in the source and on the pages, but active
  (blinking, typed into) on one side. Ctrl+Enter switches sides; a click makes its side active,
  Ctrl+click the other side, at the place clicked; each switch shows your name by the cursor for
  two seconds. With the pages active, typing edits the text there and the keys move as the
  pages show it: Left and Right to where the cursor visibly moves, Up and Down by the pages'
  lines (an equation counting as one), Home and End to the ends of the pages' line, all with
  Shift to select. The mouse works as in a word processor: drag, Shift+click, a double or
  triple click (dragging on by words or lines), and the right button's Cut, Copy, Paste and
  Select all. Enter starts a new paragraph, or in a list a new item (an empty item ends the
  list); Shift+Enter breaks the line; Esc clears the selection. Ctrl+Up and Ctrl+Down go by paragraphs on either side. In an equation, a small source lens opens under it with the
  equation's source and the cursor (display math makes room on the page for it): type there,
  leave with the arrows or Esc, or go to the source with Ctrl+Enter.
- **Zoom** (Ctrl+wheel, Ctrl+plus and minus, Ctrl+0, or the View menu) acts on the active side:
  the source's font size, or the pages' zoom. Ctrl+wheel acts on the side under the pointer.
- **One side at a time** (`Ctrl+\`, or the View menu): only the side where the cursor is active
  shows, filling the window, so Ctrl+Enter, Ctrl+click or the button beside Share switches
  between the source and the pages. Side by side is the default.
- **The main file** is the one compiled (a file's menu in the Files panel: "Compile this file");
  typstuff remembers it for each project folder.
- **Share…** starts a live session and gives an invite code. Someone with a clone of the same
  repository, at the same commit, opens it and joins with the code.
- **Save & push** (Ctrl+S): one device in the session, the *scribe*, commits for everyone: an
  autosave to `typstuff/live/<branch>` about every 30 seconds, and after a minute of quiet (or on
  Ctrl+S) one commit per person on the real branch, authored by that person. If the remote moved
  on, the scribe merges and everyone's text follows.
- Files changed by other programs while typstuff is open are merged in as your edits.
- **The margin** beside the line numbers is coloured by who last wrote each line: git blame for
  what is committed, the session for what is not.
- **History** (the rail's clock, Ctrl+Shift+H) lists pushes and their per-author commits, with
  what is not pushed yet at the top. A commit shows its diff, can be compared with now or
  restored, and the preview shows the document as it was.
- **The badge** in the top bar says whether everything is pushed; clicking it previews the
  commits a push would make, with messages you can edit.
- **Conflicts** after a merge show as cards in the editor: keep either side, both, or edit by hand.
  Pushing waits until they are resolved.
- **The toolbar** formats as a word processor does, writing Typst: the paragraph's style
  (body text, headings, lists, quote), bold, italic, underline, strikethrough, code, highlight,
  superscript and subscript, inline and display math, links, footnotes, references to labels,
  figures (an image picked from anywhere is copied into `images/`) and tables. A button is lit
  where its style is on and switches it off there; in code or math the buttons that do not
  apply fade. Shortcuts: Ctrl+B, Ctrl+I, Ctrl+U, Ctrl+Shift+X (strikethrough), Ctrl+Shift+C
  (code), Ctrl+M and Ctrl+Shift+M (math), Ctrl+Shift+K (link), Ctrl+Alt+F (footnote),
  Ctrl+Shift+8 and Ctrl+Shift+7 (lists), Ctrl+Alt+0 to Ctrl+Alt+3 (body text, headings).
- **Ctrl+F** finds in the file, in a bar over the source (Enter, Shift+Enter, F3 and Shift+F3 step;
  the matches are marked in the source and on the pages); **Ctrl+H** replaces, one at a time or
  all. **Ctrl+Shift+F** searches the project, matches in the file you're editing first, with match
  case and whole word, and replaces across it from a list of every change to tick.
- **Ctrl+K** goes to a heading, label, file or command; the Outline panel shows the document's
  structure, who is in which section and where the errors are.
- **Settings** (Ctrl+,): your name and email, the editor, autosave and push timings, servers.
- **Updates.** The AppImage checks for a newer release when it starts; the welcome screen (and Help → About) shows the version and an Update button, which installs the new AppImage beside the old one and points your launcher at it.

To try two people on one computer, give each instance its own data folder and name:

```sh
TYPSTUFF_DATA_DIR=/tmp/typstuff-ana TYPSTUFF_NAME=Ana build/linux/bin/typstuff clone-a &
TYPSTUFF_DATA_DIR=/tmp/typstuff-ben TYPSTUFF_NAME=Ben build/linux/bin/typstuff clone-b &
```

| Variable | Meaning |
|---|---|
| `TYPSTUFF_NETWORK=off` | Stay offline |
| `TYPSTUFF_BOOTSTRAP=host:port,…` | OpenDHT bootstrap nodes |
| `TYPSTUFF_DISCOVERY=…;…` | p2pdc discovery servers (`opendht URL…`, `nostr URL`, `mqtt URL`, `peerjs URL [key]`, or `none`) |
| `TYPSTUFF_STUN=host:port,…` | STUN servers, or `none` |
| `TYPSTUFF_TURN=user:password@host:port` | A TURN server, or `none` |
| `TYPSTUFF_NAME`, `TYPSTUFF_EMAIL` | Who you write as (default: git's global user) |
| `TYPSTUFF_DATA_DIR` | Where the device keys, settings, session secrets and package cache live |
| `TYPSTUFF_DHT_PORT` | A fixed DHT port, so instances on one computer can bootstrap from each other |
| `TYPSTUFF_JOIN` | An invite code to join as soon as the project opens |

## Layout

- `engine/`: the Typst engine, a Rust crate behind a C interface (`engine/include/typstuff_typst.h`).
- `src/doc/`: the session document in Yrs, and attributing its changes to authors.
- `src/git/`: git through its plumbing commands.
- `src/typst/`: the engine for C++, and the compiler thread.
- `src/project/`: an open project (folder, document, compiler) and publishing commits.
- `src/session/`: identities, the p2pdc mesh, the session protocol, and the scribe.
- `src/text/`: reading texts: line diffs, conflict blocks, outlines and search.
- `src/ui/`: the Qt Quick interface (the "Paper" design), its controls in `src/ui/qml/controls/`,
  and its fonts in `src/ui/fonts/` (Inter and JetBrains Mono, OFL; Tabler icons, MIT, cut down by
  `tools/subset-icons.py`).
- `tests/`: GoogleTest tests, including two devices in a session against a local DHT.
  `tests/app/` drives the whole app (keys, clicks, cards, layouts) under Qt Quick Test;
  [docs/testing.md](docs/testing.md) says which tests cover which feature.
