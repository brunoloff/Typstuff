import QtQuick
import QtTest
import "../../src/ui/qml/BeamerText.js" as BeamerText
import "../../src/ui/qml/BeamerReveal.js" as BeamerReveal

// SL-07 on a beamer frame: the step what is at the cursor shows from, and the edit changing it.
TestCase {
    name: "BeamerReveal"

    readonly property string frame: "\\begin{frame}{T}\n  \\begin{itemize}\n    \\item First\n    \\item<2-> Second\n"
        + "  \\end{itemize}\n  Plain words.\n  \\uncover<3->{Later.}\n\\end{frame}\n"
    function slide() { return BeamerText.slides(frame)[0] }
    function applied(e) { return frame.slice(0, e.from) + e.text + frame.slice(e.to) }

    function test_the_step_at_the_cursor() {
        compare(BeamerReveal.stepAt(frame, slide(), frame.indexOf("Second")), { step: "2", possible: true, by: "item" })
        compare(BeamerReveal.stepAt(frame, slide(), frame.indexOf("Later")), { step: "3", possible: true, by: "uncover" })
        compare(BeamerReveal.stepAt(frame, slide(), frame.indexOf("First")), { step: "", possible: true, by: "" })
        verify(!BeamerReveal.stepAt(frame, slide(), frame.indexOf("{T}")).possible, "the frame's own line")
    }
    function test_items_get_and_lose_their_specification() {
        const on = applied(BeamerReveal.reveal(frame, slide(), frame.indexOf("First"), 3))
        verify(on.indexOf("\\item<3-> First") >= 0, on)
        const off = applied(BeamerReveal.reveal(frame, slide(), frame.indexOf("Second"), NaN))
        verify(off.indexOf("\\item Second") >= 0, off)
    }
    function test_uncover_changed_or_taken_away_and_words_wrapped() {
        verify(applied(BeamerReveal.reveal(frame, slide(), frame.indexOf("Later"), 2)).indexOf("\\uncover<2->{Later.}") >= 0)
        verify(applied(BeamerReveal.reveal(frame, slide(), frame.indexOf("Later"), NaN)).indexOf("\n  Later.\n") >= 0)
        verify(applied(BeamerReveal.reveal(frame, slide(), frame.indexOf("Plain"), 2)).indexOf("  \\uncover<2->{Plain words.}") >= 0)
        compare(BeamerReveal.reveal(frame, slide(), frame.indexOf("Plain"), NaN), null, "always already")
    }
    function test_a_step_is_checked() {
        compare(BeamerReveal.checkStep(frame, slide(), "4"), { step: 4 })
        verify(BeamerReveal.checkStep(frame, slide(), "9").error !== undefined)
        verify(isNaN(BeamerReveal.checkStep(frame, slide(), "").step))
    }
}
