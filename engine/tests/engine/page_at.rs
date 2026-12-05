//! The first page showing anything of the call around a place: a slide of an image alone too.

use typstuff_typst::caret::carets;
use typstuff_typst::compile::compile;
use typstuff_typst::page_at::page_at;
use typstuff_typst::paths::project_file;
use typstuff_typst::world::{Options, Project};

fn page_of(main: &str, cursor: usize) -> Option<usize> {
    let mut project = Project::new(&Options::default());
    project
        .files
        .set_text(project_file("main.typ").unwrap(), main);
    let compiled = compile(&mut project).expect("the main file exists");
    let document = compiled.document.expect("compiling succeeds");
    page_at(&document, &compiled.sources["main.typ"], cursor)
}

const DECK: &str = "#let slide(body) = [#pagebreak(weak: true)#body]\n\
    #slide[Words.]\n\
    \n\
    #slide[\n#set align(center)\n\n#rect(width: 2cm)\n]\n\
    #slide[More words.]\n";

#[test]
fn a_slide_of_a_shape_alone_has_its_page() {
    let second = DECK.find("#slide[\n#set").unwrap();
    assert_eq!(page_of(DECK, second + 1), Some(1));
    assert_eq!(
        page_of(DECK, second),
        Some(1),
        "from its `#`, as the outline gives it"
    );
    assert_eq!(page_of(DECK, DECK.find("More").unwrap()), Some(2));
}

#[test]
fn a_call_that_shows_nothing_has_no_page() {
    let main = "#let x = calc.abs(-1)\nText.\n";
    assert_eq!(page_of(main, main.find("abs").unwrap()), None);
}

#[test]
fn the_cursor_in_a_slide_of_a_shape_alone_shows_on_its_page() {
    let mut project = Project::new(&Options::default());
    project
        .files
        .set_text(project_file("main.typ").unwrap(), DECK);
    let compiled = compile(&mut project).expect("the main file exists");
    let document = compiled.document.expect("compiling succeeds");
    let second = DECK.find("#slide[\n#set").unwrap();
    let found = carets(&document, &compiled.sources["main.typ"], second);
    assert_eq!(found.len(), 1, "{found:?}");
    assert!(
        found[0].page == 1 && !found[0].exact,
        "by the shape, not the slide before: {found:?}"
    );
}
