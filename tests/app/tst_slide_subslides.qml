import QtQuick
import QtTest
import Typstuff

// A typslides slide's steps that never show (an #only inside an #uncover: typslides counts only
// those at the slide's top level) and pages too many (its `subslides:` past its steps): the amber
// mark on its last page and the dock's slide row offer the `subslides:` that is right, one step
// to undo. The deck names typslides in a comment and defines its own slide, which honours
// `subslides:` as typslides' does (auto: 3 pages, the count of the slides here).
AppCase {
    name: "SlideSubslides"

    readonly property string head: "// A typslides deck: #import \"@preview/typslides:1.4.0\": *\n"
        + "#set page(width: 16cm, height: 9cm)\n"
        + "#let slide(title: none, subslides: auto, body) = for k in range(1, (if subslides == auto { 3 } else { subslides }) + 1) [#pagebreak(weak: true)\n== #title\n\n#body]\n"
        + "#let pause = []\n#let uncover(spec, body) = body\n#let only(spec, body) = body\n\n"
    readonly property string body: "[\n- First.\n#pause\n- Second.\n#uncover(\"3-\")[- Third. #only(\"4\")[Fourth.] #only(\"5-\")[Fifth.]]\n]\n"
    readonly property string doc: head + "#slide(title: [One])" + body

    function initTestCase() {
        openProject({ "main.typ": doc }, "main.typ")
        tryVerify(() => preview.pageList.count === 3, 10000, "a page for each step typslides counts: " + preview.pageList.count)
    }
    function init() {
        failOnWarning(/TypeError|ReferenceError/)
        setText(doc, 0)
        toSource()
        tryVerify(() => slideMap().slides.length === 1, 3000, "the slide found on the pages")
    }
    function slideMap() { return preview.pageDock.slideMap }
    function offerMark() { return slideMap().stepPlaces.find(p => p.offer !== undefined) }
    function stepsButton() {
        tryVerify(() => preview.pageCards.isOpen && findChild(preview.pageCards.cardItem, "slideStepsOffer") !== null, 3000)
        return findChild(preview.pageCards.cardItem, "slideStepsOffer")
    }

    // SL-06: the amber mark offers every step; a click writes subslides: 5 in the call.
    function test_the_mark_shows_every_step() {
        tryVerify(() => offerMark() !== undefined, 3000, JSON.stringify(slideMap().stepPlaces))
        compare([offerMark().page, offerMark().offer.count], [2, 5], "on the slide's last page, for 5 steps")
        toPage()
        tryVerify(() => findChild(preview.pageList.itemAtIndex(2), "stepMark") !== null, 3000)
        const mark = findChild(preview.pageList.itemAtIndex(2), "stepMark")
        verify(mark.offers && mark.offerTip.indexOf("Click to show all 5 steps") >= 0, mark.offerTip)
        mouseClick(mark)
        settle()
        compare(text(), head + "#slide(title: [One], subslides: 5)" + body)
        tryVerify(() => preview.pageList.count === 5, 5000, "every step a page: " + preview.pageList.count)
        tryVerify(() => offerMark() === undefined, 3000, "nothing more to offer")
        editor.undo()
        compare(text(), doc, "one step to undo")
    }
    // SL-06: the dock's slide row offers it too, in a slide called with only its body.
    function test_the_dock_shows_every_step() {
        setText(head + "#slide" + body, 0)
        toPage()
        place(at("Second", 2))
        const button = stepsButton()
        tryVerify(() => button.visible, 3000)
        compare(button.text, "Show all 5 steps")
        mouseClick(button)
        settle()
        compare(text(), head + "#slide(subslides: 5)" + body)
        verify(!button.visible, "nothing more to offer")
    }
    // SL-06: subslides: past the steps (the nested reveals gone) makes pages that repeat the last
    // step: marked "+2"; the steps alone make 3, so it is taken away.
    function test_pages_too_many_are_taken_away() {
        const plain = "[\n- First.\n#pause\n- Second.\n#uncover(\"3-\")[- Third.]\n]\n"
        setText(head + "#slide(title: [One], subslides: 5)" + plain, 0)
        tryVerify(() => offerMark() !== undefined && offerMark().label === "+2", 3000, JSON.stringify(slideMap().stepPlaces))
        compare([offerMark().page, offerMark().extra], [4, 2], "on the last of the 5 pages")
        toPage()
        place(at("Second", 2))
        const button = stepsButton()
        tryVerify(() => button.visible, 3000)
        compare(button.text, "Remove subslides: 5")
        mouseClick(button)
        settle()
        compare(text(), head + "#slide(title: [One])" + plain)
        tryVerify(() => preview.pageList.count === 3, 5000)
    }
    // Out of a typslides deck nothing is offered: the steps are marked as they were.
    function test_not_offered_out_of_typslides() {
        setText(doc.replace("A typslides deck: #import \"@preview/typslides:1.4.0\": *", "A deck"), 0)
        tryVerify(() => slideMap().stepPlaces.some(p => p.past !== undefined), 3000, JSON.stringify(slideMap().stepPlaces))
        verify(offerMark() === undefined, JSON.stringify(slideMap().stepPlaces))
        toPage()
        place(at("Second", 2))
        verify(!stepsButton().visible)
    }
}
