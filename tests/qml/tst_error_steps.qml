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
    // A package's file is never gone to (F8); the status bar still names its problem.
    function test_package_files_are_not_gone_to() {
        verify(ErrorSteps.inPackage("@preview/typslides:1.4.0/typslides.typ"))
        verify(!ErrorSteps.inPackage("main.typ"))
        verify(!ErrorSteps.inPackage("@notes/draft.typ"), "a project folder named with an @")
        const withPackage = diagnostics.concat([{ path: "@preview/a:1.0.0/lib.typ", start: 1, error: true }])
        compare(ErrorSteps.next(withPackage, "main.typ", 40, 1).path, "ch.typ", "past the last: not the package's")
        compare(ErrorSteps.next([withPackage[4]], "main.typ", 0, 1), null)
        compare(ErrorSteps.first([withPackage[4]]).path, "@preview/a:1.0.0/lib.typ", "the status bar names it")
    }
}
