import QtQuick
import QtTest
import Typstuff

// PR-19, PR-26, PR-27, PR-29…PR-31, CM-12, HI-09: what the app says after the person's own
// commands (an export, the first save, a refresh that found nothing), closing a project with
// uncommitted edits, the files that are not the project's, and the history's rows.
AppCase {
    name: "Feedback"

    readonly property var files: ({
        "main.typ": "= Feedback\n\nFirst page.\n\n#pagebreak()\n\nSecond page.\n",
    })

    function initTestCase() {
        openProject(files, "main.typ", true)
    }
    function init() {
        if (!Workspace.isOpen || Workspace.folder !== folder)
            reopen()
        toSource()
        toast().shown = false
        toast().text = ""
    }
    function reopen() {
        verify(Workspace.openFolder(folder), Workspace.message)
        tryCompare(editor, "path", "main.typ")
        settle()
    }
    function toast() { return findChild(editor, "toast") }
    // The items under an item with this objectName, in order.
    function itemsNamed(item, name) {
        let found = []
        for (const child of item.children) {
            if (child.objectName === name)
                found.push(child)
            found = found.concat(itemsNamed(child, name))
        }
        return found
    }
    function remoteMain() { return AppTest.git(folder + "/../remote.git", ["show", "main:main.typ"]) }
    // An edit to main.typ, then waits until the remote has it (when pushed is true).
    function editAndSave(words, pushed) {
        place(after("First page"))
        type(words)
        win.menuAction("push")
        if (pushed)
            tryVerify(() => remoteMain().indexOf(words.trim()) >= 0, 20000, "pushed: " + Workspace.scribe.statusText)
    }

    // PR-19: the toast names the file and its pages, and offers to open it and its folder,
    // through the dialog's opener (nothing opens for real here).
    function test_export_says_pages_and_offers_to_open() {
        const dialog = win.pdfDialogItem
        const opened = []
        const opener = dialog.opener
        dialog.opener = url => opened.push(String(url))
        Workspace.exportPdf("file://" + folder + "/out.pdf")
        tryCompare(toast(), "text", "Exported out.pdf (2 pages)", 5000)
        const actions = itemsNamed(toast(), "toastAction")
        compare(actions.map(a => a.text), ["Open", "Show in folder"])
        compare(opened.length, 0, "nothing opens by itself")
        mouseClick(actions[0])
        mouseClick(actions[1])
        compare(opened, ["file://" + folder + "/out.pdf", "file://" + folder])
        dialog.opener = opener
    }
    // One page is a page.
    function test_export_of_one_page() {
        const out = AppTest.makeProject({})
        setText("= One\n\nJust this.\n")
        tryCompare(preview.pageList, "count", 1, 5000)
        Workspace.exportPdf("file://" + out + "/one.pdf")
        tryCompare(toast(), "text", "Exported one.pdf (1 page)", 5000)
        setText(files["main.typ"])
    }

    // CM-12: the first save says what Ctrl+S did, once it is done; the next ones say nothing.
    function test_first_save_says_it_pushed() {
        const notice = findChild(win, "saveNotice")
        notice.told = false
        editAndSave(" saved once", true)
        tryCompare(toast(), "text", "Saved and pushed to origin", 10000)
        toast().text = ""
        editAndSave(" and twice", true)
        wait(300)
        compare(toast().text, "", "said once only")
    }
    // A push that fails says so.
    function test_a_failed_push_says_so() {
        const notice = findChild(win, "saveNotice")
        notice.told = false
        AppTest.git(folder, ["remote", "set-url", "origin", folder + "/../missing.git"])
        editAndSave(" not pushed", false)
        tryVerify(() => toast().text.indexOf("Saved, but the push failed") === 0, 20000, toast().text)
        AppTest.git(folder, ["remote", "set-url", "origin", folder + "/../remote.git"])
        win.menuAction("push")
        tryVerify(() => remoteMain().indexOf("not pushed") >= 0, 20000, "pushed again")
    }
    // In a folder without git, a save is a save.
    function test_saving_a_plain_folder_says_saved() {
        const plain = AppTest.makeProject({ "main.typ": "= Plain\n\nText.\n" })
        verify(Workspace.openFolder(plain), Workspace.message)
        tryCompare(editor, "path", "main.typ")
        win.menuAction("push")
        tryCompare(toast(), "text", "Saved", 5000)
    }

    // PR-26: Close project sits by Quit, and asks first when edits would stay uncommitted.
    function test_close_project_is_by_quit() {
        const menu = findChild(win, "menu:File").menu
        compare(menu.itemAt(menu.count - 2).objectName, "closeProjectItem")
        compare(menu.itemAt(menu.count - 1).text, "Quit")
    }
    function test_close_confirms_uncommitted_edits() {
        Workspace.settings.pushOnQuit = false
        const dialog = findChild(win, "closeProject")
        place(after("Second page"))
        type(" uncommitted")
        tryVerify(() => Workspace.scribe.unpushedAuthors.length > 0, 5000)
        win.menuAction("close")
        tryVerify(() => dialog.opened, 2000, "asks first")
        verify(Workspace.isOpen, "still open")
        dialog.close()
        win.menuAction("close")
        tryVerify(() => dialog.opened, 2000)
        mouseClick(findChild(dialog.contentItem, "closeAnyway"))
        tryVerify(() => !Workspace.isOpen, 3000, "closed")
        Workspace.settings.pushOnQuit = true
        reopen()
        verify(text().indexOf(" uncommitted") >= 0, "the edit is kept in the files")
    }
    function test_close_without_edits_closes_at_once() {
        win.menuAction("push")
        tryVerify(() => Workspace.scribe.unpushedAuthors.length === 0 && !Workspace.scribe.busy, 20000)
        Workspace.settings.pushOnQuit = false
        win.menuAction("close")
        verify(!Workspace.isOpen, "nothing to ask")
        Workspace.settings.pushOnQuit = true
    }

    // PR-27: a refresh that finds nothing says so; one that finds a file does not.
    function test_refresh_says_no_changes() {
        win.showPanel("files")
        const button = findChild(win, "refreshFiles")
        mouseClick(button)
        tryCompare(toast(), "text", "No changes in the folder", 2000)
        toast().text = ""
        verify(AppTest.writeFile(folder, "notes.txt", "new\n"))
        mouseClick(button)
        tryVerify(() => Workspace.files.indexOf("notes.txt") >= 0, 2000)
        compare(toast().text, "", "a refresh that found something says nothing")
        verify(Workspace.removeFile("notes.txt"))
    }
    // PR-29: coming back to the window reads the folder again, a moment later and not again
    // within a few seconds.
    function test_refresh_when_the_window_is_back() {
        const refresh = findChild(win, "folderRefresh")
        verify(refresh !== null)
        refresh.last = 0
        const other = Qt.createQmlObject("import QtQuick; Window { width: 100; height: 100; visible: true }", AppTest)
        tryVerify(() => other.visible, 3000)
        other.requestActivate()
        tryVerify(() => other.active && !win.active, 3000, "another window to the front")
        verify(AppTest.writeFile(folder, "back.pdf", "%PDF-1.7\n"))
        focusMain()
        verify(refresh.timer.running, "read once the window is back")
        tryVerify(() => Workspace.otherFiles.indexOf("back.pdf") >= 0, 3000)
        verify(AppTest.writeFile(folder, "again.pdf", "%PDF-1.7\n"))
        refresh.run()
        verify(Workspace.otherFiles.indexOf("again.pdf") < 0, "not again so soon")
        other.destroy()
        focusMain()
    }
    // PR-30: a file the commit opened does not have (an export) is not part of the project;
    // texts and committed files are.
    function test_files_outside_the_project_are_marked() {
        verify(AppTest.writeFile(folder, "talk.pdf", "%PDF-1.7\n"))
        Workspace.rescanFolder()
        const row = path => Workspace.fileTree([]).find(r => r.path === path)
        tryVerify(() => row("talk.pdf") !== undefined, 2000)
        verify(row("talk.pdf").outside, "an export is not the project's")
        verify(!row("main.typ").outside)
        AppTest.git(folder, ["add", "talk.pdf"])
        AppTest.git(folder, ["commit", "-q", "-m", "Add the talk"])
        reopen()
        verify(!row("talk.pdf").outside, "committed, it is")
    }

    // HI-09: saves in a row with one message are one row, counted; the push is named by its
    // authors; the title shows in full on hover.
    function test_history_rows() {
        editAndSave(" one", true)
        editAndSave(" two", true)
        // The local branch follows the push a moment later.
        tryVerify(() => {
            Workspace.history.refresh()
            const groups = Workspace.history.groups
            return groups.length > 0 && groups[0].commits[0].repeats >= 2
        }, 5000, AppTest.git(folder, ["log", "--format=%h %p %an/%cn %s", "-5", "main"]))
        const group = Workspace.history.groups[0]
        verify(group.title.indexOf("pushed by") < 0 && group.title.indexOf("Tester") > 0, group.title)
        const first = group.commits[0]
        win.showPanel("history")
        tryVerify(() => findChild(win.sidePanelItem, "commitRow") !== null, 3000, "the rows are shown")
        settle(300) // the panel laid out at its width, its rows made again for the refresh
        const row = findChild(win.sidePanelItem, "commitRow")
        const tip = findChild(row, "commitTip")
        mouseMove(win.contentItem, 5, 5)
        mouseMove(row, 10, 5)
        tryVerify(() => tip.visible, 3000, "the title on hover")
        verify(tip.text.indexOf(first.subject) === 0, tip.text)
        const place = tip.contentItem.mapToItem(null, 0, 0)
        verify(place.x >= row.mapToItem(null, 0, 0).x && place.y >= row.mapToItem(null, 0, row.height).y,
               "under the row, not off the window's edge: " + JSON.stringify(place))
        mouseMove(win.contentItem, 10, win.height - 10)
        win.showPanel("files")
    }

    // HI-09: a row of saves counts the lines its diff shows (from before the first save to after
    // the last), not each save's summed: a line changed by each save is one line changed.
    function test_a_rows_numbers_are_its_diffs() {
        editAndSave(" alpha", true)
        editAndSave(" beta", true)
        let row = null
        tryVerify(() => {
            Workspace.history.refresh()
            row = Workspace.history.groups[0].commits[0]
            return row.repeats >= 2 && row.subject.indexOf("main.typ") >= 0
        }, 5000, "a row of saves")
        Workspace.history.select(row.hash)
        tryVerify(() => Workspace.history.selected.loading === false, 5000)
        const files = Workspace.history.selected.files
        compare(row.added, files.reduce((n, f) => n + f.added, 0), "added")
        compare(row.removed, files.reduce((n, f) => n + f.removed, 0), "removed")
        Workspace.history.clearSelection()
    }
    // PR-31: closing the project reads the welcome's cards again (its last commit is later than
    // when it opened).
    SignalSpy { id: recentsSpy; target: Workspace; signalName: "recentsChanged" }
    function test_recent_cards_read_again_on_close() {
        recentsSpy.clear()
        Workspace.closeProject()
        verify(recentsSpy.count >= 1, "read again")
        const card = Workspace.recents.find(r => r.path === folder)
        verify(card !== undefined && card.detail.indexOf("last commit") === 0, JSON.stringify(card))
        reopen()
    }
}
