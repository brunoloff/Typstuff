import QtQuick
import QtTest
import "../../src/ui/qml/SlideText.js" as SlideText
import "../../src/ui/qml/RevealEdits.js" as RevealEdits

// "Reveal from step" on what a real deck writes: uncover and only in code (a #stack's bullets),
// list items, and slides revealed by #pause lines (RevealEdits.js, RevealPlaces.js,
// RevealPauses.js).
TestCase {
    name: "Reveal"

    readonly property string head: "#import \"@preview/typslides:1.4.0\": *\n#show: typslides.with(ratio: \"16-9\")\n\n"
    // As the tester's talk: bullets of a #stack, revealed in code, inside an #only of markup.
    readonly property string stacked: head + "#slide(title: [KW])[\n  #set text(size: 22pt)\n"
        + "  #only(\"2-7\", stack(spacing: 0.45cm,\n"
        + "    uncover(\"2-\", bullet[Alice gets $x$.]),\n"
        + "    uncover(\"4-\", bullet[#em[Goal:] talk until both know.]),\n"
        + "    bullet[Each bit splits the rectangle.],\n"
        + "  ))\n]\n"
    readonly property string paused: head + "#slide(title: [Three take-home messages])[\n"
        + "- Switching lemmas stop at depth 3\n#pause\n- Communication games give a new route\n#pause\n- Depth 4 is open\n"
        + "#framed[\n  Inside a frame.\n]\n]\n"

    function applied(text, edit) { return text.slice(0, edit.from) + edit.text + text.slice(edit.to) }
    function slide(text) { return SlideText.slides(text)[0] }
    function reveal(text, needle, step) { return RevealEdits.reveal(text, slide(text), text.indexOf(needle), step) }
    function step(text, needle) { return RevealEdits.stepAt(text, slide(text), text.indexOf(needle)) }

    // An uncover written in code is read and its step changed: not a new #uncover around the
    // whole stack (which was "# is not valid in code").
    function test_uncover_in_code_is_edited() {
        compare(step(stacked, "Goal"), { step: "4", possible: true, by: "uncover" })
        const after = applied(stacked, reveal(stacked, "Goal", "5"))
        compare(after, stacked.replace("uncover(\"4-\"", "uncover(\"5-\""))
        verify(after.indexOf("#uncover") < 0, "no markup call in code")
        const cleared = applied(stacked, reveal(stacked, "Goal", ""))
        verify(cleared.indexOf("    bullet[#em[Goal:] talk until both know.],\n") >= 0, JSON.stringify(cleared))
    }
    // A bullet of the stack with no uncover: just that argument wrapped, in code.
    function test_an_argument_in_code_is_wrapped_alone() {
        compare(step(stacked, "Each bit"), { step: "", possible: true, by: "" })
        const edit = reveal(stacked, "Each bit", "6")
        const after = applied(stacked, edit)
        verify(after.indexOf("    uncover(\"6-\", bullet[Each bit splits the rectangle.]),\n") >= 0, JSON.stringify(after))
        compare(after.slice(edit.cursor, edit.cursor + 8), "Each bit", "the cursor stays on its text")
        verify(after.indexOf("#only(\"2-7\", stack(") >= 0, "the #only around the stack untouched")
    }
    // Where there is nothing of content to wrap in code: a named argument, a statement's value.
    function test_nothing_to_wrap_in_settings() {
        compare(step(stacked, "spacing").possible, true, "the #only the stack is in")
        const plain = head + "#slide[\n  #let blue = rgb(\"3059AB\")\n  #stack(spacing: 1em, [A], [B])\n]\n"
        compare(step(plain, "3059AB").possible, false, "a #let's value")
        compare(reveal(plain, "3059AB", "2"), null)
        compare(reveal(plain, "spacing", "2"), null, "a named argument")
        compare(applied(plain, reveal(plain, "B]", "2")), plain.replace("[B]", "uncover(\"2-\", [B])"))
    }
    // The other forms an uncover or only takes, cleared to what reads the same there.
    function test_clearing_each_form() {
        const text = head + "#slide[\n  #stack(uncover(\"2-\")[A], [B])\n  #only(\"3-\", stack([C]))\n  #uncover(\"4-\", [D])\n]\n"
        compare(step(text, "A]").step, "2")
        verify(applied(text, reveal(text, "A]", "")).indexOf("#stack([A], [B])") >= 0, "a trailing block in code stays a block")
        verify(applied(text, reveal(text, "stack([C", "")).indexOf("\n  #stack([C])\n") >= 0, "a call in markup gets its #")
        verify(applied(text, reveal(text, "D]", "")).indexOf("\n  D\n") >= 0, "a block in markup is its markup")
    }
    // A list item is wrapped after its marker: a list without pauses keeps one list.
    function test_a_list_item_is_wrapped_after_its_marker() {
        const text = head + "#slide[\n- One\n+ Two\n12. Three\n]\n"
        compare(applied(text, reveal(text, "Two", "2")), text.replace("+ Two", "+ #uncover(\"2-\")[Two]"))
        compare(applied(text, reveal(text, "Three", "3")), text.replace("12. Three", "12. #uncover(\"3-\")[Three]"))
        compare(reveal(text, "One", "1"), null, "step 1 is always")
    }
    // In a slide of #pause lines an item's step is counted from them, and moved by them: no
    // #uncover, which would leave its bullet showing at the steps before.
    function test_pauses_give_and_move_the_step() {
        compare(step(paused, "Communication"), { step: "2", possible: true, by: "pause" })
        compare(step(paused, "Depth 4"), { step: "3", possible: true, by: "pause" })
        const later = applied(paused, reveal(paused, "Communication", "3"))
        verify(later.indexOf("#pause\n#pause\n- Communication") >= 0, JSON.stringify(later))
        verify(later.indexOf("#uncover") < 0)
        const earlier = applied(paused, reveal(paused, "Depth 4", "2"))
        verify(earlier.indexOf("route\n- Depth 4") >= 0, JSON.stringify(earlier))
        const always = applied(paused, reveal(paused, "Communication", ""))
        verify(always.indexOf("depth 3\n- Communication") >= 0, JSON.stringify(always))
    }
    function test_pauses_cannot_go_before_the_item_above() {
        compare(reveal(paused, "Switching", ""), null, "the first: nothing above to take")
        const edit = reveal(paused, "Depth 4", "1")
        verify(applied(paused, edit).indexOf("route\n- Depth 4") >= 0, "only the pause right above it goes")
        compare(applied(paused, edit).slice(edit.cursor, edit.cursor + 5), "Depth")
    }
    // Inside a frame after a pause: its step is the pause's, and a later one is an #uncover
    // (pauses work only in the slide's own body); an earlier one cannot be.
    function test_nested_content_after_a_pause() {
        compare(step(paused, "Inside"), { step: "3", possible: true, by: "pause" })
        verify(applied(paused, reveal(paused, "Inside", "4")).indexOf("  #uncover(\"4-\")[Inside a frame.]") >= 0)
        compare(reveal(paused, "Inside", "2"), null)
    }
    // As the tester's talk: a caption inside a call that an uncover wraps (round 25, u2/u3): the
    // field shows that uncover's step and edits it, not a new uncover around the caption.
    readonly property string portraits: head + "#slide(title: [Game])[\n  #grid(columns: 2,\n"
        + "    uncover(\"2-\",portrait(\"knuth.png\", [The algorithm Designer]))\n"
        + "    + uncover(\"5-\", say(blue)[A claim]),\n"
        + "    uncover(\"4-\", stack([Left], [Right])),\n  )\n]\n"
    function test_the_uncover_around_a_call_is_the_captions() {
        compare(step(portraits, "algorithm"), { step: "2", possible: true, by: "uncover" })
        const after = applied(portraits, reveal(portraits, "algorithm", "3"))
        compare(after, portraits.replace("uncover(\"2-\",portrait", "uncover(\"3-\",portrait"))
        compare(step(portraits, "A claim").step, "5", "the nearest uncover, inside the sum")
        compare(step(portraits, "Right]").step, "", "one of a stack's several: its own")
    }
    // The step typed is checked: a number, at most one past the slide's last step (99 wrote
    // 98 #pause lines); nothing is "always".
    function test_the_step_typed_is_checked() {
        compare(RevealEdits.checkStep(paused, slide(paused), "4"), { step: 4 }, "one past the last (3)")
        compare(RevealEdits.checkStep(paused, slide(paused), " 2 "), { step: 2 })
        verify(isNaN(RevealEdits.checkStep(paused, slide(paused), "").step), "nothing: always")
        const tooMany = RevealEdits.checkStep(paused, slide(paused), "99")
        verify(tooMany.error.indexOf("At most 4") === 0, tooMany.error)
        verify(RevealEdits.checkStep(paused, slide(paused), "abc").error.indexOf("number") >= 0)
        verify(RevealEdits.checkStep(paused, slide(paused), "0").error !== undefined, "no step 0")
        compare(RevealEdits.checkStep(stacked, slide(stacked), "8"), { step: 8 }, "only(\"2-7\") reaches 7, in code too")
        verify(RevealEdits.checkStep(stacked, slide(stacked), "9").error !== undefined)
    }
}
