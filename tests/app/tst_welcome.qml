import QtQuick
import QtTest
import Typstuff

// PR-01: the welcome screen's four ways in. Each card stays inside the screen's column and shows
// all of its text, wrapped, at the usual width and in a narrow window; in a build with LaTeX's
// engine that includes the longer "A Typst document or a LaTeX article".
AppCase {
    name: "Welcome"

    function initTestCase() {
        launch()
        Workspace.closeProject()
        tryVerify(() => !Workspace.isOpen, 5000, "no project is open")
    }

    function cards() {
        const row = findChild(win, "welcomeActions")
        verify(row !== null, "the welcome screen's cards")
        return row.children.filter(c => c.visible && findChild(c, "detail") !== null)
    }
    function inside(item, card) {
        const r = item.mapToItem(card, 0, 0, item.width, item.height)
        return r.x >= 0 && r.y >= 0 && r.x + r.width <= card.width + 0.5 && r.y + r.height <= card.height + 0.5
    }
    function checkCards() {
        const all = cards()
        compare(all.length, 4)
        const row = all[0].parent
        const column = row.parent
        for (const card of all) {
            const box = card.mapToItem(column, 0, 0, card.width, card.height)
            verify(box.x >= 0 && box.x + box.width <= column.width + 0.5 && column.width <= win.width,
                   "the card " + findChild(card, "title").text + " is inside the column")
            fuzzyCompare(card.width, all[0].width, 0.5, "the cards are as wide as each other: " + all.map(c => c.width))
            for (const name of ["title", "detail"]) {
                const t = findChild(card, name)
                verify(!t.truncated, t.text + " is shown whole")
                verify(t.contentWidth <= t.width + 0.5 && t.contentHeight <= t.height + 0.5, t.text + " fits its box")
                verify(inside(t, card), t.text + " is inside its card")
            }
        }
    }

    function test_the_cards_hold_their_text() {
        if (AppTest.hasLatexEngine())
            compare(findChild(cards()[0], "detail").text, "A Typst document or a LaTeX article")
        checkCards()
    }
    function test_a_narrow_window() {
        const wide = win.width
        const cardWidth = cards()[0].width
        win.width = 560 // or the window's least width
        try {
            tryVerify(() => cards()[0].width < cardWidth - 10, 3000, "the cards narrowed: " + cards()[0].width)
            checkCards()
            verify(cards().some(c => findChild(c, "detail").lineCount > 1), "some text wraps")
        } finally {
            win.width = wide
        }
    }
    function test_the_version_beside_the_title() {
        const version = findChild(win, "welcomeVersion")
        verify(version !== null && version.visible, "the version is shown")
        compare(version.text, Workspace.updater.version)
        verify(/^\d+\.\d+\.\d+/.test(version.text), "a version number: " + version.text)
    }
}
