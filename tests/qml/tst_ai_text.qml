import QtQuick
import QtTest
import "../../src/ui/qml/AiText.js" as AiText

// The assistant's Typst answers, shown as Markdown in the dock.
TestCase {
    name: "AiText"

    function test_strong_and_emphasis_become_markdowns() {
        compare(AiText.markdown("From the Greek *perimetros*, _the_ perimeter."),
                "From the Greek **perimetros**, *the* perimeter.")
    }
    function test_headings_and_numbered_items() {
        compare(AiText.markdown("= Origin\n+ first\n- second"), "**Origin**\n1. first\n- second")
    }
    function test_raw_math_escapes_and_names_are_left_alone() {
        compare(AiText.markdown("`a*b` and $a * b_1$ and \\*not\\* and snake_case_name"),
                "`a*b` and $a * b_1$ and \\*not\\* and snake_case_name")
    }
    function test_an_unclosed_math_runs_to_the_end() {
        compare(AiText.markdown("cost $a*b"), "cost $a*b")
    }
}
