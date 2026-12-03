import QtQuick
import QtTest
import "../../src/ui/qml/SlideText.js" as SlideText
import "../../src/ui/qml/SlideCount.js" as SlideCount

// How many steps a typslides slide asks for and makes, and the edit of its `subslides:` that
// shows them all (written, changed, lowered or taken away), in each form of its call.
TestCase {
    name: "SlideCount"

    readonly property string head: "#import \"@preview/typslides:1.4.0\": *\n#show: typslides.with(ratio: \"16-9\")\n\n"
    readonly property string nested: "- A\n#uncover(\"3-\")[- B #only(\"4\")[C] #only(\"5-\")[D]]\n"

    function applied(text, edit) { return text.slice(0, edit.from) + edit.text + text.slice(edit.to) }
    function slideOf(text) { return SlideText.slides(text)[0] }
    function offerOf(text) { return SlideCount.offer(text, slideOf(text)) }
    // The text after the offer's edit (asserting there is one).
    function fixed(text) {
        const wanted = offerOf(text)
        verify(wanted !== null, "an offer for " + text)
        return applied(text, SlideCount.edit(text, slideOf(text), wanted))
    }

    function test_highest_step_of_a_specification_data() {
        return [
            { tag: "number", spec: "4", highest: 4 }, { tag: "open end", spec: "\"3-\"", highest: 3 },
            { tag: "range", spec: "\"2-4\"", highest: 4 }, { tag: "open start", spec: "\"-2\"", highest: 2 },
            { tag: "list", spec: "\"1, 5-\"", highest: 5 }, { tag: "array", spec: "(1, \"6-\")", highest: 6 },
            { tag: "nothing", spec: "", highest: 1 },
        ]
    }
    function test_highest_step_of_a_specification(data) {
        compare(SlideCount.highestStep(data.spec), data.highest)
    }
    function test_nested_reveals_are_not_counted_by_typslides() {
        const text = head + "#slide(title: [T])[\n" + nested + "]\n"
        compare(SlideCount.needs(text, slideOf(text)), { highest: 5, auto: 3 })
        const top = head + "#slide[\n- A\n#pause\n- B\n#only(\"2-4\")[C]\n]\n"
        compare(SlideCount.needs(top, slideOf(top)), { highest: 4, auto: 4 }, "the top level's reveals and pauses")
    }
    // A reveal's body given in its parentheses is as much its body: one inside it is nested (an
    // #uncover left open swallows the next); the specification alone is read for its step.
    function test_a_body_in_the_parentheses_nests_too() {
        const open = head + "#slide[\n#grid(columns: 2,\n  uncover(\"2-\", text(size: 30pt)[A]) + uncover(\"5-\", [B]),\n"
            + "  uncover(\"4-\", box[C]\n  + uncover(\"6-\", [D])),\n)\n]\n"
        compare(SlideCount.needs(open, slideOf(open)), { highest: 6, auto: 5 })
        compare(SlideCount.label(offerOf(open)), "Show all 6 steps")
        const closed = open.replace("box[C]\n", "box[C])\n").replace("[D])),", "[D]),")
        compare(SlideCount.needs(closed, slideOf(closed)), { highest: 6, auto: 6 }, "side by side: not nested")
        compare(offerOf(closed), null)
    }
    function test_show_all_steps_in_each_form_of_the_call_data() {
        return [
            { tag: "title", call: "#slide(title: [T])[", after: "#slide(title: [T], subslides: 5)[" },
            { tag: "body only", call: "#slide[", after: "#slide(subslides: 5)[" },
            { tag: "empty parentheses", call: "#slide()[", after: "#slide(subslides: 5)[" },
            { tag: "trailing comma", call: "#slide(title: [T],)[", after: "#slide(title: [T], subslides: 5)[" },
            { tag: "too small", call: "#slide(subslides: 3, title: [T])[", after: "#slide(subslides: 5, title: [T])[" },
            { tag: "auto", call: "#slide(title: [T], subslides: auto)[", after: "#slide(title: [T], subslides: 5)[" },
            { tag: "blank slide", call: "#blank-slide(back-color: white)[", after: "#blank-slide(back-color: white, subslides: 5)[" },
        ]
    }
    function test_show_all_steps_in_each_form_of_the_call(data) {
        const text = head + data.call + "\n" + nested + "]\n"
        compare(SlideCount.label(offerOf(text)), "Show all 5 steps")
        compare(fixed(text), head + data.after + "\n" + nested + "]\n")
        compare(offerOf(fixed(text)), null, "nothing more to offer once written")
    }
    function test_too_large_is_lowered_or_taken_away_data() {
        const lower = "- A\n#uncover(\"2-\")[- B #only(\"3\")[C]]\n"
        return [
            { tag: "lowered", body: lower, call: "#slide(title: [T], subslides: 6)[", after: "#slide(title: [T], subslides: 3)[", label: "Lower subslides: to 3" },
            { tag: "last", body: "#pause\n- B\n", call: "#slide(title: [T], subslides: 4)[", after: "#slide(title: [T])[", label: "Remove subslides: 4" },
            { tag: "first", body: "#pause\n- B\n", call: "#slide(\n  subslides: 4,\n  title: [T],\n)[", after: "#slide(\n  title: [T],\n)[", label: "Remove subslides: 4" },
            { tag: "alone", body: "#pause\n- B\n", call: "#slide(subslides: 4)[", after: "#slide[", label: "Remove subslides: 4" },
        ]
    }
    function test_too_large_is_lowered_or_taken_away(data) {
        const text = head + data.call + "\n- A\n" + data.body + "]\n"
        compare(SlideCount.label(offerOf(text)), data.label)
        compare(fixed(text), head + data.after + "\n- A\n" + data.body + "]\n")
        compare(offerOf(fixed(text)), null)
    }
    function test_nothing_to_offer_data() {
        return [
            { tag: "every step shows", text: head + "#slide(title: [T])[\n- A\n#pause\n- B\n]\n" },
            { tag: "right count", text: head + "#slide(subslides: 5)[\n" + nested + "]\n" },
            { tag: "count is an expression", text: head + "#slide(subslides: n)[\n" + nested + "]\n" },
            { tag: "not typslides", text: "#slide(title: [T])[\n" + nested + "]\n" },
            { tag: "title slide", text: head + "#title-slide[\n" + nested + "]\n" },
        ]
    }
    function test_nothing_to_offer(data) {
        compare(offerOf(data.text), null)
    }
}
