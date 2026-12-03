import QtQuick
import QtTest
import Typstuff

// BR-01…BR-06: bug reports. The Record button follows the setting; a recording of keys and
// clicks becomes a report folder with the project at the start and the end, the events, the
// log, screenshots and a test skeleton; Discard writes nothing.
AppCase {
    name: "BugReport"

    readonly property var bugs: Workspace.bugs
    readonly property string mainText: "= Main\n\nHello world.\n\n#include \"other.typ\"\n"

    function initTestCase() { openProject({ "main.typ": mainText, "other.typ": "Other text.\n" }) }
    function init() {
        Workspace.settings.bugReports = true
        if (editor.path !== "main.typ")
            openFile("main.typ")
        if (text() !== mainText)
            setText(mainText)
        toSource()
    }
    function cleanup() {
        if (bugs.recording)
            bugs.stop()
        tryVerify(() => !bugs.saving, 10000)
        dialog().close() // discards
        compare(bugs.pending, false)
    }

    function button() { return findChild(win.contentItem, "recordButton") }
    function dialog() { return findChild(win, "bugReportDialog") }
    function dialogButton(name) { return findChild(dialog().contentItem, name) }
    function events(report) {
        return AppTest.readFile(report, "events.jsonl").trim().split("\n").map(line => JSON.parse(line))
    }
    // Saves the pending report with a message typed into the dialog; returns its folder.
    function saveWith(message) {
        tryVerify(() => dialog().opened, 3000, "the Report bug dialog opens")
        tryVerify(() => dialog().messageField.activeFocus, 3000, "the message field has the keyboard")
        typeRaw(message)
        mouseClick(dialogButton("saveButton"))
        tryVerify(() => !bugs.pending && !bugs.saving, 10000, "the report is saved")
        tryVerify(() => !dialog().visible, 3000, "the dialog closes")
        verify(bugs.lastReport !== "")
        return bugs.lastReport
    }

    // BR-01: the setting shows and hides the Record button.
    function test_setting_shows_the_button() {
        Workspace.settings.bugReports = false
        verify(!button().visible, "hidden while the setting is off")
        Workspace.settings.bugReports = true
        verify(button().visible, "shown while it is on")
    }
    // BR-01: the setting is in Settings → Editor.
    function test_settings_checkbox() {
        const settings = findChild(win, "settingsDialog")
        settings.openPage("editor")
        tryVerify(() => settings.opened)
        const box = findChild(settings.contentItem, "bugReportsBox")
        verify(box.visible && box.checked)
        mouseClick(box)
        compare(Workspace.settings.bugReports, false)
        mouseClick(box)
        compare(Workspace.settings.bugReports, true)
        settings.close()
        tryVerify(() => !settings.visible)
    }
    // BR-02, BR-03, BR-05: record, type and click, stop, describe, save.
    function test_record_type_click_and_save() {
        place(after("Hello"))
        mouseClick(button())
        verify(bugs.recording, "the Record button starts a recording")
        type(" there")
        mouseClick(area, 40, 10)
        settle(100)
        mouseClick(button())
        verify(!bugs.recording && bugs.pending, "the button stops it")
        compare(bugs.summary.files, ["main.typ"])
        verify(bugs.summary.events > 6, "keys and clicks were recorded: " + bugs.summary.events)
        const report = saveWith("Typing went wrong")
        for (const file of ["report.json", "report.md", "events.jsonl", "log.txt", "end.diff",
                            "tst_repro.qml", "start/main.typ", "start/other.typ", "end/main.typ",
                            "screenshots/01-start.png"])
            verify(AppTest.exists(report, file), "the report has " + file)
        verify(!AppTest.exists(report, "end/other.typ"), "only changed files are in end/")
        compare(AppTest.readFile(report, "start/main.typ"), mainText)
        verify(AppTest.readFile(report, "end/main.typ").indexOf("Hello there world.") >= 0)
        verify(AppTest.readFile(report, "end.diff").indexOf("+Hello there world.") >= 0)
        const json = JSON.parse(AppTest.readFile(report, "report.json"))
        compare(json.message, "Typing went wrong")
        compare(json.view.start.file, "main.typ")
        compare(json.view.start.cursor, mainText.indexOf("Hello") + 5)
        compare(json.view.start.side, "source")
        verify(json.environment.build.version !== "" && json.environment.build.commit !== "")
        compare(json.environment.settings.bugReports, true)
        verify(AppTest.readFile(report, "report.json").indexOf("tester@example.org") < 0, "no email")
        const recorded = events(report)
        verify(recorded.some(e => e.type === "keyPress" && e.text === "t"), "typed keys")
        verify(recorded.some(e => e.type === "mousePress" && e.target.indexOf("EditorPane") >= 0),
               "the click, on the editor")
        const repro = AppTest.readFile(report, "tst_repro.qml")
        verify(repro.indexOf("keyClick(\"t\", Qt.NoModifier)") >= 0, repro)
        verify(repro.indexOf("Typing went wrong") >= 0)
    }
    // BR-04: Discard writes nothing.
    function test_discard_writes_nothing() {
        const before = AppTest.entries(bugs.folder)
        bugs.start()
        type("x")
        bugs.stop()
        tryVerify(() => dialog().opened)
        mouseClick(dialogButton("discardButton"))
        tryVerify(() => !dialog().visible)
        verify(!bugs.pending)
        compare(AppTest.entries(bugs.folder), before)
    }
    // BR-03: switching files during a recording is part of it.
    function test_recording_across_a_file_switch() {
        bugs.start()
        openFile("other.typ")
        place(0)
        type("More ")
        openFile("main.typ")
        bugs.stop()
        compare(bugs.summary.files.slice().sort(), ["main.typ", "other.typ"])
        const report = saveWith("Switching files")
        compare(AppTest.readFile(report, "end/other.typ"), "More " + AppTest.readFile(report, "start/other.typ"))
        verify(events(report).some(e => e.type === "view" && JSON.parse(e.detail).file === "other.typ"),
               "the switch is in the events")
    }
    // BR-02: Report a bug without recording: a snapshot of now.
    function test_snapshot() {
        bugs.snapshot()
        verify(bugs.pending)
        const report = saveWith("Now")
        verify(AppTest.exists(report, "screenshots/01-start.png"))
        verify(AppTest.exists(report, "screenshots/02-stop.png"))
        verify(!AppTest.exists(report, "end/main.typ"), "nothing changed")
    }
    // BR-02: Ctrl+Shift+B starts and stops a recording.
    function test_shortcut() {
        keyClick(Qt.Key_B, Qt.ControlModifier | Qt.ShiftModifier)
        verify(bugs.recording)
        keyClick(Qt.Key_B, Qt.ControlModifier | Qt.ShiftModifier)
        verify(bugs.pending)
    }
    // BR-06: opening another project stops the recording, keeping what it had.
    function test_opening_another_project_stops_it() {
        const first = folder
        bugs.start()
        type("y")
        // Not main.typ: the editor keeps a file of the same path from the last project.
        const other = AppTest.makeProject({ "index.typ": "Other project.\n" })
        verify(Workspace.openFolder(other))
        verify(!bugs.recording && bugs.pending)
        compare(bugs.summary.stoppedBecause, "another project was opened")
        tryVerify(() => dialog().opened)
        dialog().close()
        verify(Workspace.openFolder(first))
        tryVerify(() => editor.path !== "", 5000)
        settle()
    }
}
