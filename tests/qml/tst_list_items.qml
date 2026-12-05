import QtQuick
import QtTest
import "../../src/ui/qml/ListItems.js" as ListItems

// ED-07: the list items Enter continues, Typst's and LaTeX's.
TestCase {
    name: "ListItems"

    function test_typsts_markers() {
        const item = ListItems.itemOf("  - words", "typst")
        compare(item.indent, "  ")
        compare(item.marker, "-")
        compare(item.length, 4)
        compare(ListItems.next("3.", "typst"), "4.")
        verify(ListItems.itemOf("\\item a", "typst") === null)
    }
    function test_latexs_items() {
        const item = ListItems.itemOf("  \\item words", "latex")
        compare(item.marker, "\\item")
        compare(item.length, 8)
        compare(ListItems.itemOf("\\item[Term] b", "latex").marker, "\\item[Term]")
        verify(ListItems.itemOf("\\itemize", "latex") === null, "another command")
        verify(ListItems.itemOf("- a", "latex") === null)
        compare(ListItems.next("\\item[Term]", "latex"), "\\item")
        verify(ListItems.empty("  \\item ", ListItems.itemOf("  \\item ", "latex")))
        verify(!ListItems.empty("\\item a", ListItems.itemOf("\\item a", "latex")))
    }
    function test_an_empty_item_leaves_the_list() {
        const text = "\\begin{itemize}\n  \\item a\n  \\item \n\\end{itemize}\nAfter"
        const lineStart = text.indexOf("  \\item \n")
        const lineEnd = text.indexOf("\n", lineStart)
        const out = ListItems.leaving(text, lineStart, lineEnd)
        const edited = text.slice(0, out.from) + out.text + text.slice(out.to)
        compare(edited, "\\begin{itemize}\n  \\item a\n\\end{itemize}\n\nAfter")
        compare(out.cursor, edited.indexOf("\n\nAfter") + 1, "on a line of its own after the list")
        verify(ListItems.leaving("\\item \nmore", 0, 6) === null, "no \\end next")
    }
    function test_what_replaces_the_marker_put() {
        verify(ListItems.typedOver("latex").includes("\\"))
        verify(ListItems.typedOver("typst").includes("-"))
    }
    function test_rows_enter_makes() {
        const t = "#stack(\n  bullet[one],\n)"
        const at = t.indexOf("one") + 3
        const edit = ListItems.callItem(t, at)
        compare(edit.text, "\n  bullet[],")
        compare(edit.cursor, edit.at + 1 + "  bullet[".length)
        compare(ListItems.callItem("plain words", 5), null)
        const table = "\\begin{tabular}{ll}\na & b\n\\end{tabular} after"
        const row = ListItems.tableRow(table, table.indexOf(" b") + 2)
        compare(row.text, " \\\\\n")
        compare(ListItems.tableRow(table, table.indexOf("after")), null, "past the table")
        compare(ListItems.environmentAt("\\begin{a}\\begin{b}\\end{b}x", 27), "a")
    }
}
