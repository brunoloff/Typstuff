# typstuff — bug reports

typstuff can record what goes wrong while it is being used, so that someone else (a person or
an agent) can reproduce it without asking. Features BR-01…BR-06 in [features.md](features.md).

## Making one

1. Settings → Editor → Bug reports (on by default in development builds, off in releases:
   `TYPSTUFF_RELEASE_BUILD`, see [BUILDING.md](BUILDING.md)).
2. Click **Record** in the top bar (or Ctrl+Shift+B). A red dot and the time show.
3. Do what goes wrong.
4. Click **Stop** (or Ctrl+Shift+B). The Report bug dialog asks what went wrong and what you
   expected; **Save** keeps the report, **Discard** drops it.

Help → Report a bug now makes a report of how things are without recording; Help → Show bug
reports opens the folder. Reports stay on the computer: nothing is sent anywhere.

## The folder

Each report is a folder `<data folder>/bug-reports/<yyyy-MM-dd-HHmmss>/` (the data folder is
`TYPSTUFF_DATA_DIR`, else the platform's, such as `~/.local/share/typstuff/typstuff`). A folder
is written whole under a `.partial` name and then renamed.

| File | What it holds |
|---|---|
| `report.md` | The message, a summary, how to reproduce, the environment and the interface at the start, for people |
| `report.json` | The same, for programs: `message`, `started`/`stopped`/`durationMs`, `environment` (`build`: version, commit, `release`; Qt; `system`; `screens`; `windows`; `settings`), `view.start` / `view.end`, `project` (folder, texts, binaries, skipped binaries with their sizes, `changed`), `git`, `events`, `screenshots` |
| `start/` | Every text file of the project as the editors held it when the recording started (saved or not), and its other files up to 2 MB each (20 MB in all); larger ones are listed in `project.skippedBinaries` |
| `git.patch` | When the project is in a git repository with a commit: the working tree's changes since `git.commit`, from the repository's root (`git apply --binary git.patch`). `git.prefix` is the project's folder in the repository |
| `end/`, `end.diff` | The texts that changed during the recording, as they ended, and a unified diff from `start/` |
| `events.jsonl` | One JSON object per line, in order (see below) |
| `log.txt` | What typstuff logged during the recording (`+<ms> <level> [<category>] <message>`), at most 5000 lines |
| `screenshots/` | The window with the keyboard at the start and the stop, every 5 s and after clicks (at most one every 2 s), at most 30 |
| `tst_repro.qml` | A Qt Quick Test skeleton reproducing the recording (below) |

### The interface's state (`view`)

`file` (the file in the editor), `side` (`source` or `page`: where the cursor is active), `panel`
(`files`, `outline`, `search`, `history`, `style`), `sidebarOpen`, `layout` (`side by side`, `one
side`, `windows`), `pagesZoom`, `editorFontSize`, `previewingCommit` (a past commit shown from
History), `windowWidth`, `windowHeight`, `devicePixelRatio`; and at the start and the end also
`cursor`, `anchor` (the other end of the selection), `editorScrollY`, `pagesScrollY`,
`activeFocus`.

### Events

Every event has `ms` (since the recording started) and `type`:

| `type` | Fields |
|---|---|
| `keyPress`, `keyRelease` | `key` (Qt::Key), `keyName` (`Key_A`), `text`, `modifiers` (`ShiftModifier\|ControlModifier`), `autoRepeat`, `target` (the item with the keyboard) |
| `mousePress`, `mouseRelease`, `doubleClick`, `mouseMove` (only with a button held, at most one per 16 ms) | `x`, `y` (in the window, logical pixels), `button`, `buttons`, `modifiers`, `target` (the item under the pointer) |
| `wheel` | `x`, `y`, `angleDelta` (`{x, y}`, 120 a notch), `buttons`, `modifiers`, `target` |
| `focus` | `detail`: the item that has the keyboard now |
| `view` | `detail`: the parts of `view` that changed, as JSON (a file switch is `{"file":"other.typ"}`) |

Input events also have `window` (its title). A `target` is the item's path from the window's
root, by QML type and objectName (`…/EditorPane/QQuickColumnLayout/ScrollView/QQuickFlickable/QQuickItem/TextArea`),
the last 14 levels. While a password field has the keyboard, keys are recorded without `key` or
`text` (`detail` says so). At most 20 000 events are kept; `events.dropped` counts the rest.

## Reproducing a report

1. Make the project of `start/` (or check out `git.commit` and apply `git.patch`), open it,
   and put the editor where `view.start` says.
2. Replay `events.jsonl`, looking at the screenshots for the layout.
3. Or start from `tst_repro.qml`: copy it into `tests/app/` and run it with
   `QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME= build/linux/tests/typstuff_app_tests -input tests/app/tst_repro.qml`.
   It opens the starting texts (`openProject`), sizes the window as it was, goes to the side
   and the cursor of the start, and replays the keys and clicks on the window
   (`keyClick`, `mouseClick`, `mouseDoubleClickSequence`, drags as press, moves and release,
   `mouseWheel`), with focus and view changes as comments. It is a skeleton: coordinates are
   the recorded window's, so another layout or font may need other ones; images and fonts are
   not passed to `openProject` (copy them from `start/` into `tests/app/data`); and what should
   have happened is for you to write at the end, from the message, before fixing the bug.

## Reloading a new build

A development build (not built with `TYPSTUFF_RELEASE_BUILD`) watches its own program file.
When a newer one has been written and has stayed the same for a moment (a build finished),
**New build · Reload** shows in the top bar, beside Record. A click keeps what the window shows
(the file, the selection, the side the cursor is on, where the source and the pages are
scrolled, the zoom, the side panel, the window's size) in `reload-view.json` in the data folder,
quits as typstuff always does (saving, pushing), then starts the new program on the same
project with `TYPSTUFF_RELOAD_VIEW` naming that file. The new build opens the project at its
place, then puts back the rest, and removes the file. The other variables of the environment
(the data folder, the launcher's name) carry over.
