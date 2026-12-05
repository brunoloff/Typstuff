import QtQuick
import QtTest
import "../../src/ui/qml/LatexTables.js" as LatexTables
import "../../src/ui/qml/Cards.js" as Cards

// The table strip on a LaTeX tabular: read into the table model, edited and written again.
TestCase {
    name: "LatexTables"

    readonly property string doc: "\\begin{tabular}{|l|c|}\n  \\hline\n  A1 & B1 \\\\\n  \\hline\n"
        + "  A2 & \\multicolumn{1}{r}{B2} \\\\\n  A3 \\\\\n\\end{tabular}\n"
    function table(t) {
        return { name: "tabular", environment: true, range: { start: t.indexOf("\\begin"), end: t.indexOf("\\end{tabular}") + 12 } }
    }
    function model(t) { return LatexTables.read(t, table(t)) }
    function written(t, m, focused) {
        const w = LatexTables.write(m, focused, "", t, table(t))
        return { text: t.slice(0, w.from) + w.text + t.slice(w.to), at: w.from + w.focus }
    }
    function cellAt(t, m, needle) { return LatexTables.cellAt(m, t.indexOf(needle)) }

    function test_a_tabular_is_read() {
        const m = model(doc)
        compare(m.widths, ["|l", "|c"])
        compare(m.tail, "|")
        const cells = m.entries.filter(e => e.kind === "cell")
        compare(cells.map(e => e.body), ["A1", "B1", "A2", "B2", "A3", ""])
        compare(cells.map(e => e.row), [0, 0, 1, 1, 2, 2])
        verify(cells[0].header && !cells[2].header, "the first row, a rule under it, is the header")
        compare(m.entries.filter(e => e.kind === "other").map(e => e.text), ["\\hline", "\\hline"])
        compare(doc.slice(cells[3].start, cells[3].end), "B2")
        compare(LatexTables.isTabular("tabularx"), true)
    }
    function test_written_again_unchanged_but_for_the_layout() {
        const w = written(doc, model(doc), null)
        compare(w.text, "\\begin{tabular}{|l|c|}\n  \\hline\n  A1 & B1 \\\\\n  \\hline\n"
                + "  A2 & B2 \\\\\n  A3 &  \\\\\n\\end{tabular}\n")
    }
    function test_rows_and_columns() {
        let m = model(doc)
        LatexTables.insertRow(m, cellAt(doc, m, "A1"), true)
        let w = written(doc, m, m.focus)
        verify(w.text.indexOf("A1 & B1 \\\\\n  \\hline\n   &  \\\\\n  A2") >= 0, w.text)
        compare(w.text.slice(w.at - 3, w.at + 2), "\n   &")
        m = model(doc)
        LatexTables.insertColumn(m, cellAt(doc, m, "B1"), true)
        w = written(doc, m, null)
        verify(w.text.indexOf("{|l|cl|}") >= 0 && w.text.indexOf("A1 & B1 &  \\\\") >= 0, w.text)
        m = model(doc)
        LatexTables.deleteColumn(m, cellAt(doc, m, "A1"))
        verify(written(doc, m, null).text.indexOf("{|c|}\n  \\hline\n  B1 \\\\") >= 0)
    }
    function test_merging_and_the_header() {
        let m = model(doc)
        const a = cellAt(doc, m, "A1")
        LatexTables.merge(m, a, "right")
        let w = written(doc, m, a)
        verify(w.text.indexOf("\\multicolumn{2}{c}{A1 B1} \\\\") >= 0, w.text)
        compare(w.text.slice(w.at - 5, w.at + 1), "A1 B1}")
        compare(LatexTables.merge(model(doc), cellAt(doc, model(doc), "A1"), "down"), null)
        m = model(doc)
        LatexTables.toggleHeader(m)
        verify(written(doc, m, null).text.indexOf("A1 & B1 \\\\\n  A2") >= 0, "the rule under the header goes")
        const plain = "\\begin{tabular}{ll}\na & b \\\\\nc & d\n\\end{tabular}"
        m = model(plain)
        LatexTables.toggleHeader(m)
        verify(written(plain, m, null).text.indexOf("a & b \\\\\n  \\hline\n  c & d \\\\") >= 0)
    }
    function test_the_card_for_a_tabular() {
        const info = { calls: [{ name: "\\textbf" }, table(doc), { name: "table", environment: true }], reference: null, labelled: null }
        compare(Cards.chooseCard(info, [], [], "latex"), "table")
        compare(Cards.cardForCall("tabular", "latex", table(doc)), "table")
    }
}
