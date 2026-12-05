import QtQuick
import QtTest
import "../../src/ui/qml/SlideText.js" as SlideText
import "../../src/ui/qml/SlideEdits.js" as SlideEdits
import "../../src/ui/qml/RevealEdits.js" as RevealEdits

// A deck's slides read from its source (where each starts and ends, its steps), and the edits
// of whole slides and of the steps things are revealed from.
TestCase {
    name: "Slides"

    readonly property string deck: "#import \"@preview/typslides:1.4.0\": *\n"
        + "#show: typslides.with(ratio: \"16-9\")\n\n"
        + "#front-slide(title: [Talk])\n\n"
        + "#slide(title: [One])[\n- A (half-open [0, 1) interval $[0, 1)$\n- \"quoted ] text\" // a ] in a comment\n]\n\n"
        + "= Part\n\n"
        + "#slide(title: [Two])[\n- B\n#pause\n- C\n#uncover(\"3-\")[D]\n]\n"

    function applied(text, edit) { return text.slice(0, edit.from) + edit.text + text.slice(edit.to) }
    function titles(text) { return SlideText.slides(text).map(s => text.slice(s.start, s.end).split("\n")[0]) }

    function test_slides_are_the_calls_with_their_brackets() {
        const list = SlideText.slides(deck)
        compare(list.length, 3)
        compare(list.map(s => s.name), ["front-slide", "slide", "slide"])
        compare(deck.slice(list[1].start, list[1].end).split("\n").pop(), "]", "math, strings and comments do not end it")
        verify(deck.slice(list[2].start, list[2].end).endsWith("#uncover(\"3-\")[D]\n]"))
    }
    function test_slides_inside_code_or_comments_are_not_slides() {
        const text = "#let slide(title: none, body) = [\n#slide[inner]\n]\n// #slide[commented]\n```\n#slide[raw]\n```\nA #slide[mid-line]\n#slide[real]\n"
        compare(titles(text), ["#slide[real]"])
    }
    function test_an_unclosed_slide_is_not_one() {
        compare(titles("#slide(title: [A])[\n- open\n\n#slide[B]\n"), [], "the rest is inside it, unclosed")
    }
    function test_a_touying_deck_of_headings() {
        const text = "#import \"@preview/touying:0.6.1\": *\n\n= Part\n\n== First\n\nText.\n\n== Second\n- x\n\n=== Not a slide\n"
        compare(titles(text), ["= Part", "== First", "== Second"])
        const last = SlideText.slides(text)[2]
        verify(text.slice(last.start, last.end).endsWith("=== Not a slide"))
        compare(SlideText.slides(text.replace("touying", "other")).length, 0, "headings make slides only in touying")
    }
    // A long document that is not a deck has no slides, found without reading it all; a slide
    // call at its end is still found.
    function test_a_long_document_without_slides() {
        let text = "= Notes\n\n"
        while (text.length < 300000)
            text += "A paragraph with [brackets], $x$ and #emph[a call] in it.\n\n"
        const t0 = Date.now()
        compare(SlideText.slides(text).length, 0)
        verify(Date.now() - t0 < 50, "took " + (Date.now() - t0) + " ms")
        compare(titles(text + "#slide[last]\n"), ["#slide[last]"])
    }
    function test_slide_at_a_position() {
        const list = SlideText.slides(deck)
        compare(SlideText.slideAt(list, deck.indexOf("- B")), 2)
        compare(SlideText.slideAt(list, deck.indexOf("= Part")), -1, "between slides")
        compare(SlideText.slideAt(list, list[1].start), 1, "at its line's start")
    }
    function test_steps_of_a_slide() {
        const list = SlideText.slides(deck)
        const steps = SlideText.steps(deck, list[2])
        compare(steps.map(s => [s.kind, s.number]), [["pause", 2], ["uncover", 3]])
        compare(steps[0].shown, deck.indexOf("- C"))
        compare(steps[1].shown, deck.indexOf("D]"))
        compare(SlideText.steps(deck, list[1]).length, 0)
        compare(SlideText.firstStep("\"-3\""), 1)
        compare(SlideText.firstStep("(2, 4)"), 2)
    }
    // Called in code (an argument of #grid) a reveal has no "#"; one of another name ending so,
    // or a method, is not one.
    function test_steps_called_in_code() {
        const t = "#slide[\n#grid(columns: 2, uncover(\"2-\", [A]),\n  only(3)[B], my-only(4)[C], x.uncover(5)[D])\n]\n"
        const steps = SlideText.steps(t, SlideText.slides(t)[0])
        compare(steps.map(s => [s.kind, s.number]), [["uncover", 2], ["only", 3]])
        compare(steps.map(s => s.position), [t.indexOf("uncover"), t.indexOf("only(3)")], "at the name")
    }

    function test_animated_slides() {
        verify(SlideText.animatedAt(deck, deck.indexOf("- B")), "a slide with a pause")
        verify(!SlideText.animatedAt(deck, deck.indexOf("- A")), "one without steps")
        verify(!SlideText.animatedAt(deck, deck.indexOf("= Part")), "between slides")
    }

    function test_delete_a_slide_and_its_blank_lines() {
        const list = SlideText.slides(deck)
        const edit = SlideEdits.remove(deck, list[1])
        const after = applied(deck, edit)
        compare(titles(after), ["#front-slide(title: [Talk])", "#slide(title: [Two])["])
        verify(after.indexOf("[Talk])\n\n= Part") >= 0, JSON.stringify(after))
        compare(after.slice(edit.cursor, edit.cursor + 6), "= Part", "the cursor on what came next")
    }
    function test_delete_the_last_slide_keeps_the_line_end() {
        const list = SlideText.slides(deck)
        const after = applied(deck, SlideEdits.remove(deck, list[2]))
        verify(after.endsWith("= Part\n"), JSON.stringify(after.slice(-20)))
    }
    function test_duplicate_puts_the_cursor_in_the_copy() {
        const list = SlideText.slides(deck)
        const at = deck.indexOf("- B")
        const edit = SlideEdits.duplicate(deck, list[2], at)
        const after = applied(deck, edit)
        compare(SlideText.slides(after).length, 4)
        compare(after.slice(edit.cursor, edit.cursor + 3), "- B")
        verify(edit.cursor > at)
    }
    function test_move_up_and_down() {
        const list = SlideText.slides(deck)
        const at = deck.indexOf("- B")
        const up = SlideEdits.move(deck, list, 2, -1, at)
        const after = applied(deck, up)
        compare(titles(after), ["#front-slide(title: [Talk])", "#slide(title: [Two])[", "#slide(title: [One])["])
        compare(after.slice(up.cursor, up.cursor + 3), "- B", "the cursor moves with it")
        verify(after.endsWith("]\n\n= Part\n"), "the rest keeps its order: " + JSON.stringify(after))
        compare(SlideEdits.move(deck, list, 0, -1, 0), null, "the first goes no higher")
        compare(SlideEdits.move(deck, list, 2, 1, at), null, "the last no lower")
        const down = applied(deck, SlideEdits.move(deck, list, 0, 1, 0))
        compare(titles(down)[0], "#slide(title: [One])[")
    }
    function test_move_to_the_end() {
        const list = SlideText.slides(deck)
        const edit = SlideEdits.moveTo(deck, list, 0, 3, list[0].start)
        const after = applied(deck, edit)
        compare(titles(after)[2], "#front-slide(title: [Talk])")
        compare(after.slice(edit.cursor, edit.cursor + 7), "#front-")
        compare(SlideEdits.moveTo(deck, list, 1, 2, 0), null, "before the next one is where it is")
    }
    function test_new_slides() {
        const list = SlideText.slides(deck)
        const edit = SlideEdits.newSlide(deck, list, deck.indexOf("- B"), "steps")
        const after = applied(deck, edit)
        compare(titles(after).length, 4)
        compare(after.slice(edit.cursor - "#slide(title: [".length, edit.cursor + 2), "#slide(title: [])")
        compare(SlideText.steps(after, SlideText.slides(after)[3]).length, 2)
        compare(edit.stops.map(p => edit.text.slice(p.start, p.end)), ["First point", "Second point", "Third point", ""],
                "Tab's places, in the text written")
        compare(edit.stops[3].start, edit.text.length, "the last just after the slide: Tab out of it")
        const outside = SlideEdits.newSlide(deck, list, deck.indexOf("= Part"), "formula")
        verify(outside.block, "outside a slide, a paragraph at the cursor")
        verify(outside.text.indexOf("$ a^2") >= 0)
        compare(outside.stops.map(p => outside.text.slice(p.start, p.end)), ["a^2 + b^2 = c^2", ""])
        const plain = SlideEdits.newSlide(deck, list, deck.indexOf("- B"), "plain")
        compare(plain.stops.map(p => p.start - plain.text.length), [-2, 0], "a plain one's body, then after it")
        const headings = "#import \"@preview/touying:0.6.1\": *\n\n== First\n\nText.\n"
        const h = SlideEdits.newSlide(headings, SlideText.slides(headings), headings.indexOf("Text"), "plain")
        compare(applied(headings, h).slice(h.cursor - 3, h.cursor), "== ")
    }

    function test_reveal_wraps_a_bullet_and_edits_its_step() {
        const list = SlideText.slides(deck)
        const at = deck.indexOf("- B") + 2
        compare(RevealEdits.stepAt(deck, list[2], at), { step: "", possible: true, by: "" })
        const paused = applied(deck, RevealEdits.reveal(deck, list[2], at, "2"))
        verify(paused.indexOf("[\n#pause\n- B\n#pause\n- C") >= 0, "a slide of pauses: one more above it " + JSON.stringify(paused))
        const d = deck.indexOf("D]")
        compare(RevealEdits.stepAt(deck, list[2], d).step, "3")
        const changed = applied(deck, RevealEdits.reveal(deck, list[2], d, "4"))
        verify(changed.indexOf("#uncover(\"4-\")[D]") >= 0)
        const cleared = RevealEdits.reveal(deck, list[2], d, "")
        const plain = applied(deck, cleared)
        verify(plain.indexOf("- C\nD\n]") >= 0, JSON.stringify(plain))
        compare(plain[cleared.cursor], "D")
    }
    function test_reveal_a_paragraph_of_lines() {
        const text = "#slide[\nOne line\nand another.\n]\n"
        const slide = SlideText.slides(text)[0]
        const edit = RevealEdits.reveal(text, slide, text.indexOf("another"), "2")
        compare(applied(text, edit), "#slide[\n#uncover(\"2-\")[\nOne line\nand another.\n]\n]\n")
        compare(applied(text, edit).slice(edit.cursor, edit.cursor + 7), "another")
    }
    function test_reveal_has_nothing_on_the_slides_own_lines() {
        const list = SlideText.slides(deck)
        compare(RevealEdits.reveal(deck, list[2], list[2].start + 3, "2"), null)
        compare(RevealEdits.reveal(deck, list[2], deck.indexOf("#pause") + 2, "2"), null, "a pause's line")
        compare(RevealEdits.reveal(deck, list[2], deck.indexOf("- B"), ""), null, "nothing to clear")
    }
    // Marks at one height (within `near` points) on one page are one, numbered once each.
    function test_step_marks_at_one_height_merge() {
        const merged = SlideText.mergedMarks([
            { page: 0, x: 2, y: 50, number: 8 }, { page: 0, x: 2, y: 52, number: 8 },
            { page: 0, x: 2, y: 30, number: 2 }, { page: 0, x: 2, y: 51, number: 9 },
            { page: 1, x: 2, y: 50, number: 8 }], 9)
        compare(merged.map(m => [m.page, m.y, m.label]), [[0, 30, "2"], [0, 50, "8,9"], [1, 50, "8"]])
        const many = SlideText.mergedMarks([2, 5, 3].map(n => ({ page: 0, x: 2, y: 10, number: n })), 9)
        compare(many[0].label, "2–5")
        compare(many[0].numbers, [2, 3, 5])
        compare(SlideText.mergedMarks([], 9), [])
    }

    // A speaker note goes at the end of the slide's body, on a line of its own before its "]",
    // as indented as the body; a slide on one line gets its "]" on a line after it.
    function test_speaker_note_at_a_slides_end() {
        const text = "#slide[\n\t- One\n\t- Two\n]\n#slide[Short]\n"
        const list = SlideText.slides(text)
        const edit = SlideEdits.speakerNote(text, list[0])
        compare(applied(text, edit), "#slide[\n\t- One\n\t- Two\n\t// NOTE: \n]\n#slide[Short]\n")
        compare(applied(text, edit).slice(edit.cursor - 9, edit.cursor), "// NOTE: ")
        compare(applied(text, SlideEdits.speakerNote(text, list[1])), "#slide[\n\t- One\n\t- Two\n]\n#slide[Short\n// NOTE: \n]\n")
        const headings = "#import \"@preview/touying:0.6.1\": *\n\n== First\n\nText.\n\n== Second\n"
        const h = SlideEdits.speakerNote(headings, SlideText.slides(headings)[0])
        compare(applied(headings, h), headings.replace("Text.\n", "Text.\n// NOTE: \n"))
    }
    // Beamer's frames and overlays (BeamerText.js, through SlideText with "latex").
    readonly property string beamer: "\\documentclass{beamer}\n\\begin{document}\n"
        + "\\begin{frame}{One}\n  A \\pause B\n  \\only<3>{C} % \\pause\n\\end{frame}\n\n"
        + "% \\begin{frame} not one\n\\begin{frame}\n  \\begin{itemize}\n    \\item<+-> x\n    \\item<+-> y\n"
        + "  \\end{itemize}\n\\end{frame}\n\\end{document}\n"
    function test_beamer_frames_and_their_steps() {
        const list = SlideText.slides(beamer, "latex")
        compare(list.length, 2, "a commented \\begin{frame} is none")
        compare(beamer.slice(list[0].start, list[0].end), "\\begin{frame}{One}\n  A \\pause B\n  \\only<3>{C} % \\pause\n\\end{frame}")
        const steps = SlideText.steps(beamer, list[0], "latex")
        compare(steps.map(s => [s.kind, s.number]), [["pause", 2], ["only", 3]], "the commented \\pause left out")
        compare(beamer[steps[0].shown], "B")
        compare(beamer[steps[1].shown], "C")
        compare(SlideText.steps(beamer, list[1], "latex").map(s => s.number), [1, 2], "incremental items")
        verify(SlideText.animatedAt(beamer, beamer.indexOf("A \\pause"), "latex"))
        compare(SlideText.slides(beamer), [], "Typst's reading finds none")
    }
    function test_beamer_new_slides_and_notes() {
        const list = SlideText.slides(beamer, "latex")
        const made = SlideEdits.newSlide(beamer, list, beamer.indexOf("A \\pause"), "steps", "latex")
        verify(made.text.startsWith("\n\n\\begin{frame}{}\n  \\begin{itemize}\n    \\item<1-> First point"), made.text)
        compare(made.from, list[0].end, "after the cursor's frame")
        compare(made.cursor, list[0].end + "\n\n\\begin{frame}{".length, "in its title")
        const note = SlideEdits.speakerNote(beamer, list[0], "latex")
        const out = beamer.slice(0, note.from) + note.text + beamer.slice(note.to)
        verify(out.indexOf("  \\note{}\n\\end{frame}") > 0, out)
        compare(out.slice(note.cursor - 6, note.cursor), "\\note{")
    }
    // Beamer's command form, verbatim text, and frames that break over pages.
    function test_beamer_frame_forms() {
        const t = "\\frame{\\frametitle{A} x}\n\\begin{frame}[fragile]\n\\begin{verbatim}\n\\end{frame}\n\\end{verbatim}\n\\end{frame}\n"
                + "\\begin{frame}[allowframebreaks]{Long}\nmany\n\\end{frame}\n"
        const list = SlideText.slides(t, "latex")
        compare(list.length, 3, JSON.stringify(list))
        compare(t.slice(list[0].start, list[0].end), "\\frame{\\frametitle{A} x}")
        verify(t.slice(list[1].start, list[1].end).endsWith("\\end{verbatim}\n\\end{frame}"), "its \\end{frame} in verbatim is text")
        verify(!list[1].breaks && list[2].breaks, "allowframebreaks")
    }
}
