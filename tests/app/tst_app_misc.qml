import QtQuick
import QtTest
import Typstuff

// PR-01, PR-03…PR-05, CP-05, CF-02, CF-03, AU-01, LS-01, LS-02, LS-09, RC-04, ST-01,
// LY-10…LY-12, CM-06: the rest of the app, as far as one device offline can show it.
AppCase {
    name: "AppMisc"

    function filler(n) {
        let t = ""
        for (let i = 1; i <= n; ++i)
            t += "Paragraph " + i + " with enough words in it to fill some of the page quickly.\n\n"
        return t
    }
    readonly property string longText: "= Long\n\n" + filler(40) + "#pagebreak()\nSecond page text.\n"

    function initTestCase() { openProject({ "main.typ": longText }) }
    function init() {
        if (!Workspace.isOpen || Workspace.files.indexOf("main.typ") < 0)
            return
        toSource()
    }

    // PR-04: a folder without git saves to the folder only, with no history.
    function test_plain_folder() {
        compare(Workspace.branch, "", "no branch")
        place(after("Second page text."))
        type(" More.")
        verify(Workspace.save())
        verify(AppTest.readFile(folder, "main.typ").indexOf("Second page text. More.") >= 0)
        compare(Workspace.history.groups.length, 0, "no history")
    }
    // CP-05: only the edited page is redrawn: the other pages keep their keys.
    function test_only_changed_pages_redrawn() {
        settle()
        const list = preview.pageList
        verify(list.count >= 3, "pages: " + list.count)
        const keys = []
        for (let i = 0; i < list.count; ++i) {
            list.positionViewAtIndex(i, ListView.Beginning)
            keys.push(list.itemAtIndex(i).pageKey)
        }
        place(after("Second page text."))
        type("!")
        const now = []
        for (let i = 0; i < list.count; ++i) {
            list.positionViewAtIndex(i, ListView.Beginning)
            now.push(list.itemAtIndex(i).pageKey)
        }
        const changed = keys.filter((k, i) => k !== now[i]).length
        compare(changed, 1, "one page changed: " + JSON.stringify(keys) + " → " + JSON.stringify(now))
        compare(now[0], keys[0], "the first page is the same")
    }
    // CF-02, CF-03
    function test_conflict_cards() {
        const block = "<<<<<<< session\nOurs line.\n=======\nTheirs line.\n>>>>>>> remote\n"
        editor.replaceRange(0, 0, block)
        settle()
        tryCompare(editor.source.conflicts, "length", 1, 3000)
        compare(editor.source.conflicts[0].ours, "Ours line.\n")
        editor.source.resolveConflict(0, "both")
        settle()
        verify(text().startsWith("Ours line.\nTheirs line.\n"), JSON.stringify(text().slice(0, 40)))
        tryCompare(editor.source.conflicts, "length", 0, 3000)
        editor.replaceRange(0, "Ours line.\nTheirs line.\n".length, block)
        settle()
        tryCompare(editor.source.conflicts, "length", 1, 3000)
        editor.source.resolveConflict(0, "theirs")
        settle()
        verify(text().startsWith("Theirs line.\n= Long"), JSON.stringify(text().slice(0, 40)))
        editor.replaceRange(0, "Theirs line.\n".length, "")
        settle()
    }
    // AU-01, AU-02: the margin coloured by author.
    function test_author_margin() {
        Workspace.settings.authorMargin = false
        win.menuAction("margin")
        verify(Workspace.settings.authorMargin)
        place(0)
        type("Mine. ")
        tryVerify(() => editor.source.lineColors.length > 0 && editor.source.lineColors[0] >= 0, 3000,
                  "my line has my colour: " + JSON.stringify(editor.source.lineColors.slice(0, 3)))
        win.menuAction("margin")
        verify(!Workspace.settings.authorMargin)
        editor.replaceRange(0, "Mine. ".length, "")
        settle()
    }
    // LS-01, LS-02, LS-09: with the network off a session cannot reach anyone, but it starts
    // and gives a code, and a new code replaces it.
    function test_session_offline() {
        const code = Workspace.session.start()
        if (code === "") {
            verify(Workspace.session.status.length > 0, "says why: " + Workspace.session.status)
            return
        }
        verify(code.startsWith("typstuff:"), code)
        Workspace.session.renewCode()
        tryVerify(() => Workspace.session.inviteCode !== code, 3000, "a new code")
        Workspace.session.leave()
        tryVerify(() => !Workspace.session.active, 3000)
    }
    // RC-04: carets on the pages can be turned off, at once.
    function cursorsOf(page) {
        const sheet = preview.pageList.itemAtIndex(page).sheetItem
        for (let i = 0; i < sheet.children.length; ++i)
            if (sheet.children[i].pageCarets !== undefined)
                return sheet.children[i]
        return null
    }
    function test_cursors_on_pages_toggle() {
        place(at("Paragraph 3"))
        const cursors = cursorsOf(myCaret().page)
        verify(cursors !== null)
        tryVerify(() => cursors.pageCarets.length === 1, 2000, "my caret is drawn")
        Workspace.settings.cursorsInPages = false
        tryVerify(() => cursors.pageCarets.length === 0, 2000, "turned off")
        Workspace.settings.cursorsInPages = true
        tryVerify(() => cursors.pageCarets.length === 1, 2000, "back on")
    }
    // ST-01, LY-11, LY-12: the dialogs open from their shortcuts and menus.
    function test_dialogs_open() {
        press(Qt.Key_Comma, Qt.ControlModifier)
        settle(100)
        win.menuAction("about")
        settle(100)
        win.menuAction("share")
        settle(100)
        win.menuAction("new")
        settle(100)
        verify(win.visible)
        keyClick(Qt.Key_Escape)
        keyClick(Qt.Key_Escape)
        keyClick(Qt.Key_Escape)
        keyClick(Qt.Key_Escape)
        settle(100)
    }
    // LY-10: the Edit menu's actions act on the editor.
    function test_edit_menu_actions() {
        editor.select(at("Long"), after("Long"))
        win.menuAction("copy")
        compare(AppTest.clipboardText(), "Long")
        win.menuAction("undo")
        win.menuAction("redo")
        win.menuAction("find")
        verify(editor.findBar.opened, "Find: in the file")
        editor.findBar.close()
        win.menuAction("search")
        compare(win.panel, "search")
        win.menuAction("outline")
        compare(win.panel, "outline")
        win.menuAction("files")
        compare(win.panel, "files")
    }
    // PR-05: the project is in the recent list, newest first.
    function test_recents() {
        verify(Workspace.recents.length > 0)
        compare(Workspace.recents[0].path, folder)
    }
    // PR-03: a folder inside a repository works on that folder only.
    function test_subfolder_of_a_repository() {
        const root = AppTest.makeProject({ "book/main.typ": "= Book\n\nIn the book.\n", "other.typ": "Other.\n" }, true)
        verify(Workspace.openFolder(root + "/book"))
        tryVerify(() => editor.path === "main.typ", 5000, "paths relative to the folder: " + editor.path)
        verify(Workspace.files.indexOf("other.typ") < 0, "only that folder's files")
        compare(Workspace.branch, "main")
        verify(Workspace.openFolder(folder), "back")
        tryCompare(editor, "path", "main.typ")
    }
    // CP-04, CP-15: a first compile that fails still shows pages, its error as code, and says why.
    function test_no_pages_yet() {
        const broken = AppTest.makeProject({ "main.typ": "= Broken\n\n#nosuchfunction()\n" })
        verify(Workspace.openFolder(broken))
        tryVerify(() => Workspace.errorCount > 0, 10000, "the error")
        tryVerify(() => Workspace.errorsShownAsCode && preview.pageList.count === 1, 10000, "the page, its error as code")
        verify(Workspace.diagnostics[0].message.indexOf("nosuchfunction") >= 0, Workspace.diagnostics[0].message)
        verify(Workspace.openFolder(folder), "back")
        tryVerify(() => preview.pageList.count > 0, 10000)
    }

    // CM-06: one icon for how safe the edits are; green only at the best state the project allows.
    Component { id: saveIconMaker; SaveIcon {} }
    function lookOf(status, unsaved, note, remote) {
        const icon = createTemporaryObject(saveIconMaker, null, { status: status, unsaved: unsaved,
                                                                 remoteNote: note || "", hasRemote: remote !== false })
        return icon.look
    }
    function test_save_icon_states() {
        compare(lookOf("local", true).icon, "pencil", "a folder being edited")
        compare(lookOf("local", true).tone, "", "being edited is no warning")
        compare(lookOf("local", false).tone, "success", "saved is the best a folder gets")
        compare(lookOf("local", false).at, 1, "the folder's last step")
        compare(lookOf("unpushed", false).icon, "deviceFloppy")
        compare(lookOf("unpushed", false).tone, "", "saved but not in git is no warning")
        compare(lookOf("autosaved", false).icon, "clockCheck")
        compare(lookOf("autosaved", false).at, 2, "the safety copy is a step on the way")
        compare(lookOf("pushed", false).tone, "success", "pushed is the best a repository gets")
        compare(lookOf("pushed", false).at, 4)
        compare(lookOf("pushed", false, "origin/main has 1 new commit").tone, "accent", "news from the remote")
        compare(lookOf("pushed", true).icon, "pencil", "edits not yet in the files come first")
        compare(lookOf("conflicts", true).tone, "warning", "conflicts need you, even while editing")
        compare(lookOf("failed", false).tone, "danger", "a failed push is red")
        verify(lookOf("failed", false).detail.length > 0, "and says why it matters")
    }
    // Without a remote, committed is as far as it goes: green, and nothing said of pushing.
    function test_save_icon_without_a_remote() {
        const done = lookOf("pushed", false, "", false)
        compare(done.icon, "gitCommit")
        compare(done.tone, "success")
        compare(done.at, 3, "the last of four steps")
        verify(done.title.indexOf("Committed") === 0, done.title)
        verify(done.detail.indexOf("no remote") >= 0, done.detail)
        verify(lookOf("failed", false, "", false).title.indexOf("Commit") === 0, "a failure is the commit's")
        verify(lookOf("pushing", false, "", false).title.indexOf("Committing") === 0)
    }
    // A failure says git's own reason; a commit that could not go everywhere says where it is.
    function test_save_icon_says_why() {
        const failed = createTemporaryObject(saveIconMaker, null, { status: "failed", unsaved: false, hasRemote: false,
            error: "Push failed: common: git push origin failed (1): remote: error: refusing to update checked out branch: refs/heads/main" })
        verify(failed.look.detail.indexOf("Common: refusing to update checked out branch") === 0, failed.look.detail)
        verify(failed.look.detail.indexOf("remote:") < 0 && failed.look.detail.indexOf("safe in the files") > 0, failed.look.detail)
        const kept = createTemporaryObject(saveIconMaker, null, { status: "pushed", unsaved: false, hasRemote: false,
            notice: "common: committed in this project's copy only." })
        compare(kept.look.detail, "common: committed in this project's copy only.")
        compare(kept.look.tone, "success")
    }
    // The settings dialog: every page's rows within the dialog (long ones wrap), the values in
    // one column.
    function test_settings_fit_the_dialog() {
        const dialog = win.settingsDialogItem
        dialog.open()
        try {
            for (const page of ["account", "editor", "collaboration", "network", "packages"].concat(Workspace.latexEngine ? ["latex"] : [])) {
                dialog.page = page
                settle(100)
                const box = dialog.contentItem
                const inside = item => {
                    if (!item.visible || item.width === 0)
                        return true
                    const p = item.mapToItem(box, 0, 0)
                    return p.x + item.width <= box.width + 1 && p.y + item.height <= dialog.height + 1
                }
                const walk = item => {
                    for (const child of item.children) {
                        verify(inside(child), page + ": " + (child.text ?? child) + " past the dialog's edge")
                        walk(child)
                    }
                }
                walk(box)
            }
            dialog.page = "collaboration"
            settle(100)
            const a = findChild(dialog.contentItem, "cursorNamesBox")
            const b = findChild(dialog.contentItem, "cursorsInPagesBox")
            compare(b.mapToItem(null, 0, 0).x, a.mapToItem(null, 0, 0).x, "in the values' column")
        } finally {
            dialog.close()
        }
    }
}
