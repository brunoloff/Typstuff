import QtQuick
import QtTest
import Typstuff

// PG-02, PG-03: Up and Down on the pages of a book go down its main text: past a template's
// "Chapter 2" label, running headers, page numbers and the outline, from one chapter's file
// into the next and back, never into the template.
AppCase {
    name: "PageMotionBook"

    readonly property string templateText: "#let book(body) = {\n"
        + "  set page(width: 10cm, height: 9cm, margin: 1.6cm, numbering: \"1\",\n"
        + "    header: context { let h = query(heading.where(level: 1).before(here())); if h.len() > 0 { emph(h.last().body) } })\n"
        + "  set heading(numbering: \"1.\", supplement: [Chapter])\n"
        + "  show heading.where(level: 1): it => {\n"
        + "    pagebreak(weak: true)\n"
        + "    if it.numbering != none {\n"
        + "      text(fill: blue, [#it.supplement #context counter(heading).display(it.numbering)])\n"
        + "      v(0.75em)\n"
        + "    }\n"
        + "    it.body\n"
        + "  }\n"
        + "  body\n"
        + "}\n"
    function paragraphs(name, n) {
        let t = ""
        for (let i = 1; i <= n; ++i)
            t += name + " paragraph " + i + " has words enough to run over a line of this page.\n\n"
        return t
    }
    readonly property string oneText: "= First chapter\n\n" + paragraphs("One", 6) + "The last sentence of one.\n"
    readonly property string twoText: "= Second chapter\n\n" + paragraphs("Two", 6) + "The end of two.\n"
    readonly property string mainText: "#import \"template.typ\": book\n#show: book\n\n#outline()\n\n"
        + "#include \"one.typ\"\n#include \"two.typ\"\n"

    function initTestCase() {
        openProject({ "main.typ": mainText, "template.typ": templateText, "one.typ": oneText, "two.typ": twoText },
                    "one.typ")
        Workspace.mainFile = "main.typ"
        tryVerify(() => Workspace.carets.caretAt("two.typ", 3).page !== undefined, 10000, "it compiles: "
                  + JSON.stringify(Workspace.diagnostics))
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        if (editor.path !== "one.typ")
            openFile("one.typ")
        toPage()
    }
    function rank(c) { return c.page * 10000 + c.top }
    function headingPage(path) { return Workspace.carets.caretAt(path, 4).page }

    function test_a_heading_s_caret_is_on_its_own_page_not_the_outline() {
        verify(headingPage("one.typ") > 0, "not on the outline's page: " + headingPage("one.typ"))
        verify(headingPage("two.typ") > headingPage("one.typ"))
    }
    // From the end of a chapter, Down goes to the next chapter's heading, past its label.
    function test_down_from_a_chapter_s_end_goes_to_the_next_heading() {
        place(after("The last sentence of one."))
        press(Qt.Key_Down)
        tryCompare(editor, "path", "two.typ")
        verify(cursor() >= after("= ") - 2 && cursor() <= after("= Second chapter"),
               "on the heading's text: " + cursor())
        compare(myCaret().page, headingPage("two.typ"), "on the heading's own page")
        press(Qt.Key_Down)
        verify(text().slice(cursor() - 20, cursor()).indexOf("Two paragraph 1") >= 0
               || text().slice(cursor(), cursor() + 30).indexOf("Two paragraph 1") >= 0
               || cursor() > at("Two paragraph 1"), "then into its first paragraph: " + cursor())
        press(Qt.Key_Up)
        press(Qt.Key_Up)
        tryCompare(editor, "path", "one.typ")
        verify(cursor() >= at("The last sentence"), "and Up comes back to the end of one: " + cursor())
    }
    // Down through the whole book: always lower, never into the template.
    function test_down_through_the_book() {
        place(at("First chapter"))
        let last = rank(myCaret())
        for (let i = 0; i < 120 && !(editor.path === "two.typ" && cursor() >= at("The end of two")); ++i) {
            const before = editor.path + ":" + cursor()
            press(Qt.Key_Down)
            if (editor.path !== before.split(":")[0])
                tryVerify(() => myCaret() !== null)
            const now = editor.path + ":" + cursor()
            verify(editor.path !== "template.typ" && editor.path !== "main.typ", "Down stays in the chapters: " + now)
            verify(now !== before, "Down moves on from " + before)
            const c = myCaret()
            verify(rank(c) > last, "Down goes lower from " + before + " to " + now)
            last = rank(c)
        }
        compare(editor.path, "two.typ")
        verify(cursor() >= at("The end of two"), "Down reaches the end: " + cursor())
    }
}
