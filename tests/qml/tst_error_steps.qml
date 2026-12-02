import QtQuick
import QtTest
import "../../src/ui/qml/ErrorSteps.js" as ErrorSteps

// F8 and Shift+F8 through the errors, in reading order, round the ends; the status bar's first.
TestCase {
    name: "ErrorSteps"
    readonly property var diagnostics: [
        { path: "main.typ", start: 40, error: true },
        { path: "", start: 0, error: true },          // points nowhere: never gone to
        { path: "ch.typ", start: 5, error: false },
        { path: "main.typ", start: 10, error: true },
    ]

    function test_next_and_previous_round_the_ends() {
        compare(ErrorSteps.next(diagnostics, "main.typ", 0, 1).start, 10)
        compare(ErrorSteps.next(diagnostics, "main.typ", 10, 1).start, 40, "from an error: the next one")
        const wrapped = ErrorSteps.next(diagnostics, "main.typ", 40, 1)
        compare([wrapped.path, wrapped.start], ["ch.typ", 5], "past the last: the first, in another file")
        compare(ErrorSteps.next(diagnostics, "main.typ", 10, -1).path, "ch.typ")
        compare(ErrorSteps.next(diagnostics, "ch.typ", 0, -1).start, 40, "before the first: the last")
    }
    function test_none() {
        compare(ErrorSteps.next([], "main.typ", 0, 1), null)
        compare(ErrorSteps.next([{ path: "", start: 0, error: true }], "main.typ", 0, 1), null)
        compare(ErrorSteps.first([]), null)
    }
    function test_first_error_before_warnings() {
        const first = ErrorSteps.first(diagnostics)
        compare([first.path, first.start], ["main.typ", 10])
        compare(ErrorSteps.first([{ path: "a.typ", start: 3, error: false }]).start, 3, "no errors: the first warning")
    }
}
