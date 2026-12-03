import QtQuick
import QtTest
import PeerType

// PR-02…PR-19, CP-01…CP-04, CP-12, CP-13, HI-01…HI-08, CM-04, CM-06: projects and their files,
// compiling, history and saving, in a git repository and in a plain folder.
AppCase {
    name: "Project"

    readonly property var files: ({
        "main.typ": "= Project\n\nMain text cites @knuth.\n\n#include \"chapter/one.typ\"\n\n#bibliography(\"refs.bib\")\n",
        "chapter/one.typ": "== Chapter one\n\nChapter text.\n",
        "refs.bib": "@book{knuth, title={TAOCP}, author={Knuth, Donald}, year={1968}}\n",
        ".hidden/secret.typ": "= Hidden\n",
    })

    function initTestCase() {
        openProject(files, "main.typ", true)
    }
    function init() {
        if (editor.path !== "main.typ")
            openFile("main.typ")
        toSource()
    }
    // A message left (a folder that cannot be made says why) outlives this file's window and its
    // timer: over the next file's source, it took the clicks meant for a toast's Undo.
    function cleanup() { Workspace.dismissMessage() }

    // PR-02, PR-12, PR-17
    function test_opens_with_its_files() {
        compare(Workspace.mainFile, "main.typ", "the default main file")
        verify(Workspace.files.indexOf("chapter/one.typ") >= 0, JSON.stringify(Workspace.files))
        verify(Workspace.files.indexOf(".hidden/secret.typ") < 0, "dot folders are not read")
        compare(Workspace.branch, "main")
        verify(!Workspace.unsaved, "nothing to save yet")
    }
    // CP-12, CP-13
    function test_bibliography_and_include_compile() {
        compare(Workspace.errorCount, 0, JSON.stringify(Workspace.diagnostics))
        const c = Workspace.carets.caretAt("chapter/one.typ", 3)
        verify(c.page !== undefined, "the included file's text is placed")
        verify(Workspace.compileStatus.indexOf("Compiled in") === 0, Workspace.compileStatus)
    }
    // PR-13: edits reach the disk (autosave writes the folder; save() does it now).
    function test_edits_reach_the_disk() {
        place(after("Main text"))
        type(" saved")
        verify(Workspace.unsaved, "unsaved")
        verify(Workspace.save())
        verify(AppTest.readFile(folder, "main.typ").indexOf("Main text saved cites") >= 0)
    }
    // PR-14: another program changes a file: merged in as my edit.
    function test_changes_by_other_programs() {
        verify(AppTest.writeFile(folder, "chapter/one.typ", "== Chapter one\n\nChanged outside.\n"))
        openFile("chapter/one.typ")
        tryVerify(() => text().indexOf("Changed outside.") >= 0, 5000, "the change came in: " + JSON.stringify(text()))
    }
    // PR-09, PR-10, PR-11
    function test_new_file_main_file_and_delete() {
        verify(Workspace.newFile("extra/notes.typ"))
        verify(Workspace.files.indexOf("extra/notes.typ") >= 0)
        win.openFile("extra/notes.typ")
        tryCompare(editor, "path", "extra/notes.typ")
        editor.replaceRange(0, 0, "Notes alone.\n")
        Workspace.mainFile = "extra/notes.typ"
        settle()
        tryVerify(() => Workspace.carets.caretAt("extra/notes.typ", 2).page !== undefined, 5000, "it compiles")
        Workspace.mainFile = "main.typ"
        settle()
        verify(Workspace.removeFile("extra/notes.typ"))
        verify(Workspace.files.indexOf("extra/notes.typ") < 0)
        tryCompare(editor, "path", "main.typ", 3000, "the editor goes to the main file")
    }
    // PR-19
    function test_export_pdf() {
        const out = AppTest.makeProject({})
        Workspace.exportPdf("file://" + out + "/doc.pdf")
        tryVerify(() => AppTest.exists(out, "doc.pdf"), 5000, "the PDF is written")
        tryVerify(() => findChild(editor, "toast") && findChild(editor, "toast").text.startsWith("Exported doc.pdf ("), 3000, "and said so")
        compare(String(win.pdfDialogItem.selectedFile), "file://" + out + "/doc.pdf", "the next export suggests the same file")
        verify(AppTest.readFile(out, "doc.pdf").startsWith("%PDF"))
    }
    // Exported into the project: listed in the Files panel at once.
    function test_export_into_the_project_is_listed() {
        Workspace.exportPdf("file://" + folder + "/talk.pdf")
        tryVerify(() => Workspace.otherFiles.indexOf("talk.pdf") >= 0, 5000, JSON.stringify(Workspace.otherFiles))
    }
    // A file that cannot be made says why.
    function test_new_file_says_why_not() {
        verify(!Workspace.newFile("../x.typ"))
        verify(Workspace.message.indexOf("not inside the project") >= 0, Workspace.message)
        verify(!Workspace.newFile("main.typ"))
        verify(Workspace.message.indexOf("exists already") >= 0, Workspace.message)
        Workspace.dismissMessage()
    }
    // A message goes after a while.
    function test_a_message_goes_by_itself() {
        Workspace.notify("Something to read")
        const timer = findChild(win, "messageTimer")
        verify(timer !== null && timer.running, "timed")
        timer.triggered()
        compare(Workspace.message, "")
    }
    // An empty folder (git keeps none) is still listed after the project is opened again.
    function test_an_empty_folder_after_reopening() {
        verify(Workspace.newFolder("empty-folder"), Workspace.message)
        verify(Workspace.openFolder(folder))
        tryVerify(() => Workspace.fileTree([]).some(r => r.path === "empty-folder" && r.folder), 3000,
                  JSON.stringify(Workspace.fileTree([]).map(r => r.path)))
    }
    // CP-03, CP-04
    function test_errors_keep_the_pages() {
        const count = preview.pageList.count
        place(after("Main text"))
        Workspace.settings.closeBrackets = false // a call left open, as typed
        type(" #broken(")
        Workspace.settings.closeBrackets = true
        tryVerify(() => Workspace.errorCount > 0, 3000)
        compare(preview.pageList.count, count, "the last good pages stay")
        editor.replaceRange(at(" #broken("), after(" #broken("), "")
        settle()
        tryCompare(Workspace, "errorCount", 0, 3000)
    }

    // CM-04, CM-06, HI-01…HI-04: save and push, then the history shows it.
    function test_save_and_push_and_history() {
        pushOnce()
        const log = AppTest.git(folder + "/../remote.git", ["log", "--format=%an|%cn|%B", "main"])
        verify(log.indexOf("Pushed-with: PeerType") >= 0, "CM-05: marked as pushed with PeerType: " + log)
        verify(log.indexOf("Tester|") >= 0, "authored by me: " + log)
        verify(remoteMain().indexOf("= Project pushed") >= 0, "the remote has the edit")
        Workspace.history.refresh()
        tryVerify(() => Workspace.history.groups.length > 0, 5000)
        const first = Workspace.history.groups[0].commits[0]
        verify(first.hash.length > 7)
        Workspace.history.select(first.hash)
        tryVerify(() => Workspace.history.selected.files !== undefined, 5000, JSON.stringify(Workspace.history.selected))
        verify(Workspace.history.selected.files.some(f => f.path === "main.typ"), "the commit shows main.typ")
    }
    // An edit, pushed, for the history to show (once per run; closing the project may have
    // pushed other commits already, so it looks for the edit itself on the remote).
    function remoteMain() {
        return AppTest.git(folder + "/../remote.git", ["show", "main:main.typ"])
    }
    function pushOnce() {
        if (remoteMain().indexOf("= Project pushed") >= 0)
            return
        place(after("= Project"))
        type(" pushed")
        Workspace.saveAndPush()
        tryVerify(() => remoteMain().indexOf("= Project pushed") >= 0, 20000,
                  "pushed: " + Workspace.scribe.statusText)
    }
    // HI-02, HI-03
    function test_history_filters() {
        pushOnce()
        Workspace.history.refresh()
        tryVerify(() => Workspace.history.groups.length > 0, 5000)
        Workspace.history.file = "refs.bib"
        Workspace.history.filter = 1
        const onlyBib = Workspace.history.groups.reduce((n, g) => n + g.commits.length, 0)
        Workspace.history.filter = 0
        const all = Workspace.history.groups.reduce((n, g) => n + g.commits.length, 0)
        verify(onlyBib < all, "this file's commits only: " + onlyBib + " of " + all)
        Workspace.history.filter = 2
        verify(Workspace.history.groups.reduce((n, g) => n + g.commits.length, 0) >= 1, "mine")
        Workspace.history.filter = 0
    }
    // HI-06: the pages at a commit, and back.
    function test_preview_a_commit() {
        pushOnce()
        Workspace.history.refresh()
        tryVerify(() => Workspace.history.groups.length > 0, 5000)
        const groups = Workspace.history.groups
        const oldest = groups[groups.length - 1].commits[groups[groups.length - 1].commits.length - 1]
        win.showPanel("history")
        Workspace.previewCommit(oldest.hash)
        tryVerify(() => Workspace.previewing !== "", 5000)
        tryVerify(() => myCaret() === null, 3000, "no caret on a past commit's pages")
        Workspace.exitPreview()
        compare(Workspace.previewing, "")
        win.showPanel("files")
    }
    // HI-07, HI-08
    function test_compare_and_restore() {
        pushOnce()
        Workspace.history.refresh()
        tryVerify(() => Workspace.history.groups.length > 0, 5000)
        const groups = Workspace.history.groups
        const oldest = groups[groups.length - 1].commits[groups[groups.length - 1].commits.length - 1]
        Workspace.history.compareWithNow(oldest.hash)
        tryVerify(() => Workspace.history.selected.files !== undefined, 5000)
        Workspace.history.restore(oldest.hash)
        settle()
        tryVerify(() => text().indexOf("= Project pushed") < 0 && text().indexOf("= Project\n") === 0, 5000,
                  "restored: " + JSON.stringify(text().slice(0, 30)))
    }

    // AU-03, ST-03: who I write as (PEERTYPE_NAME and PEERTYPE_EMAIL over git's settings).
    function test_identity() {
        compare(Workspace.settings.shownName, "Tester")
        compare(Workspace.settings.shownEmail, "tester@example.org")
    }
    // CM-07: the commits a push would make, one per author.
    function test_push_preview() {
        place(after("Main text"))
        type(" preview")
        const preview = Workspace.scribe.pushPreview()
        compare(preview.length, 1, JSON.stringify(preview))
        compare(preview[0].name, "Tester")
        verify(preview[0].files.indexOf("main.typ") >= 0, preview[0].files)
        verify(preview[0].added >= 1)
        editor.replaceRange(at(" preview"), after(" preview"), "")
        settle()
    }
    // PR-08: the files panel's list; a text file chosen opens.
    function test_files_panel_opens_text_files() {
        win.showPanel("files")
        win.sidePanelItem.fileChosen("chapter/one.typ", undefined)
        tryCompare(editor, "path", "chapter/one.typ")
    }
    // Each file keeps its own undo: typing, going to another file and back, Ctrl+Z undoes it.
    function test_undo_after_switching_files() {
        place(after("Main text"))
        type(" kept")
        verify(text().indexOf("Main text kept") >= 0)
        openFile("chapter/one.typ")
        tryCompare(editor, "path", "chapter/one.typ")
        openFile("main.typ")
        tryCompare(editor, "path", "main.typ")
        press(Qt.Key_Z, Qt.ControlModifier)
        tryVerify(() => text().indexOf("Main text kept") < 0, 2000, "undone after coming back: " + JSON.stringify(text().slice(0, 60)))
    }
    // The formatting buttons are for Typst files: greyed in a .bib file.
    function test_no_formatting_in_a_bib_file() {
        const bar = findChild(win, "formatBar")
        verify(bar.markup, "a Typst file")
        openFile("refs.bib")
        tryCompare(editor, "path", "refs.bib")
        tryVerify(() => !bar.markup, 2000, "greyed in refs.bib")
    }
    // PR-27: the Files panel's refresh button lists files another program added (an exported
    // PDF, a picture); they do not show before.
    function test_refresh_shows_files_added_outside() {
        win.showPanel("files")
        verify(AppTest.writeFile(folder, "exports/talk.pdf", "%PDF-1.7\n"))
        settle(300)
        const listed = () => Workspace.fileTree([]).some(r => r.path === "exports/talk.pdf")
        verify(!listed(), "not listed until refreshed")
        const button = findChild(win, "refreshFiles")
        verify(button !== null && button.visible)
        mouseClick(button)
        tryVerify(listed, 2000, JSON.stringify(Workspace.fileTree([])))
        verify(Workspace.otherFiles.indexOf("exports/talk.pdf") >= 0)
    }
    // PR-08: the files as a tree, folders first, a folded folder's contents left out.
    function test_file_tree_folds_folders() {
        const rows = Workspace.fileTree([])
        const chapter = rows.findIndex(r => r.path === "chapter")
        verify(chapter >= 0 && rows[chapter].folder && rows[chapter].open, JSON.stringify(rows))
        compare(rows[chapter + 1].path, "chapter/one.typ")
        compare(rows[chapter + 1].depth, 1)
        verify(rows.findIndex(r => r.path === "main.typ") > chapter, "folders before files")
        const folded = Workspace.fileTree(["chapter"])
        verify(folded.every(r => r.path !== "chapter/one.typ"), JSON.stringify(folded))
        verify(folded.some(r => r.path === "chapter" && !r.open))
    }
    // PR-21, PR-22: a new folder shows while empty; a new file goes inside it.
    function test_new_folder_and_a_file_in_it() {
        verify(Workspace.newFolder("drafts"), Workspace.message)
        verify(Workspace.fileTree([]).some(r => r.path === "drafts" && r.folder))
        verify(!Workspace.newFolder("drafts"), "it exists already")
        verify(!Workspace.newFolder("../outside"), "not inside the project")
        verify(Workspace.newFile("drafts/idea.typ"), Workspace.message)
        const rows = Workspace.fileTree([])
        const drafts = rows.findIndex(r => r.path === "drafts")
        compare(rows[drafts + 1].path, "drafts/idea.typ")
        verify(Workspace.removeFile("drafts/idea.typ"))
    }
    // CU-05, PR-11: Ctrl+Enter from a Typst file the document does not use compiles that file;
    // from one it includes, the main file stays.
    function test_ctrl_enter_compiles_an_unused_file() {
        verify(Workspace.newFile("loose.typ"), Workspace.message)
        openFile("chapter/one.typ")
        toSource()
        tryVerify(() => Workspace.compileUses("chapter/one.typ"), 5000, "the include is used")
        win.toggleCursorSide()
        compare(Workspace.mainFile, "main.typ", "an included file keeps the main file")
        toSource()
        openFile("loose.typ")
        toSource()
        verify(!Workspace.compileUses("loose.typ"))
        win.toggleCursorSide()
        tryCompare(Workspace, "mainFile", "loose.typ")
        Workspace.mainFile = "main.typ"
        verify(Workspace.removeFile("loose.typ"))
        Workspace.dismissMessage()
    }
    // PR-25: a project opens where it was left: the file and the cursor in it.
    function test_reopening_goes_back_where_it_was_left() {
        openFile("chapter/one.typ")
        toSource()
        editor.setCursor(8)
        win.rememberPlace()
        verify(Workspace.openFolder(folder), Workspace.message)
        tryCompare(editor, "path", "chapter/one.typ")
        tryCompare(editor, "cursorPosition", 8)
        openFile("main.typ") // as the other tests expect it
        toSource()
        win.rememberPlace()
    }
    // PR-26: closing the project goes back to the welcome screen, its place kept.
    function test_closing_goes_back_to_the_welcome_screen() {
        openFile("chapter/one.typ")
        toSource()
        editor.setCursor(5)
        win.menuAction("close")
        verify(!Workspace.isOpen)
        compare(Workspace.files.length, 0)
        tryCompare(Workspace.carets.carets, "length", 0) // cleared on the next turn of the event loop
        verify(Workspace.openFolder(folder), Workspace.message)
        tryCompare(editor, "path", "chapter/one.typ")
        tryCompare(editor, "cursorPosition", 5)
        openFile("main.typ") // as the other tests expect it
        toSource()
        win.rememberPlace()
    }
    // PR-07: cloning a repository (here the project's own remote) opens the clone.
    function test_clone_opens_the_clone() {
        const into = AppTest.makeProject({}) + "/clone"
        const remote = folder + "/../remote.git"
        Workspace.cloneAndOpen(remote, into)
        tryVerify(() => Workspace.folder === into, 20000, "the clone opens: " + Workspace.message)
        verify(Workspace.files.indexOf("main.typ") >= 0)
        verify(Workspace.openFolder(folder), "back")
        tryCompare(editor, "path", "main.typ")
    }
    // PR-25: another project with a file of the same name shows its own text, and so does this
    // one when it comes back; an edit then changes only what was typed (it was diffed against
    // the other project's text: "= Project" became " Project").
    function test_another_project_with_the_same_file() {
        const mine = AppTest.readFile(folder, "main.typ")
        const other = AppTest.makeProject({ "main.typ": "= Other\n\nOther text.\n" })
        verify(Workspace.openFolder(other), Workspace.message)
        tryCompare(editor, "path", "main.typ")
        tryCompare(area, "text", "= Other\n\nOther text.\n")
        verify(Workspace.openFolder(folder), Workspace.message)
        tryCompare(editor, "path", "main.typ")
        tryCompare(area, "text", mine)
        toSource()
        place(after("Main text"))
        typeRaw("!")
        verify(Workspace.save())
        compare(AppTest.readFile(folder, "main.typ"), mine.replace("Main text", "Main text!"))
        compare(AppTest.readFile(other, "main.typ"), "= Other\n\nOther text.\n", "the other is untouched")
        editor.replaceRange(after("Main text"), after("Main text!"), "")
        verify(Workspace.save())
    }
    // CM-06, CM-07: hovering the save icon opens the popover with its steps; leaving closes it,
    // unless it was clicked.
    function test_save_popover_opens_on_hover() {
        const icon = findChild(win, "saveIcon")
        const popover = findChild(win, "pushPopover")
        verify(icon !== null && popover !== null)
        mouseMove(icon, icon.width / 2, icon.height / 2)
        tryVerify(() => popover.opened, 3000, "hovering opens it")
        verify(!popover.pinned)
        compare(popover.look.title, icon.look.title, "it says what the icon says")
        mouseMove(win.contentItem, 10, win.height - 10)
        tryVerify(() => !popover.opened, 3000, "leaving closes it")
        mouseClick(icon)
        tryVerify(() => popover.opened && popover.pinned, 3000, "clicking keeps it open")
        mouseMove(win.contentItem, 10, win.height - 10)
        wait(700)
        verify(popover.opened, "still open after the pointer left")
        popover.close()
    }
}
