//! The caret by a footnote's marks: after the marker in the line, and in an empty note.

use peertype_typst::caret::carets;
use peertype_typst::compile::compile;
use peertype_typst::paths::project_file;
use peertype_typst::world::{Options, Project};
use typst::syntax::Source;
use typst_layout::PagedDocument;

const TEXT: &str = "Before#footnote[] after.\n\nEnd.#footnote[Last note]\n\nNext.\n";

fn compiled() -> (PagedDocument, Source) {
    let mut project = Project::new(&Options::default());
    project
        .files
        .set_text(project_file("main.typ").unwrap(), TEXT);
    let compiled = compile(&mut project).expect("the main file exists");
    let source = compiled.sources["main.typ"].clone();
    (compiled.document.expect("compiling succeeds"), source)
}

#[test]
fn after_a_footnote_ending_a_paragraph_the_caret_is_after_its_marker() {
    let (document, source) = compiled();
    let end = carets(&document, &source, TEXT.find("End.").unwrap() + 4)[0];
    let after = carets(&document, &source, TEXT.find("note]").unwrap() + 5);
    assert_eq!(after.len(), 1, "{after:?}");
    assert!(after[0].exact);
    assert_eq!(after[0].page, end.page);
    assert!(
        (after[0].top - end.top).abs() < 6.0,
        "on the paragraph's line: {after:?} {end:?}"
    );
    assert!(
        after[0].x > end.x + 1.0,
        "after the marker: {after:?} {end:?}"
    );
}

#[test]
fn in_an_empty_footnote_the_caret_is_at_the_foot_of_the_page() {
    let (document, source) = compiled();
    let line = carets(&document, &source, TEXT.find("Before").unwrap() + 6)[0];
    let inside = carets(&document, &source, TEXT.find("[]").unwrap() + 1);
    assert_eq!(inside.len(), 1, "{inside:?}");
    assert!(inside[0].exact);
    assert!(
        inside[0].top > line.top + 300.0,
        "at the foot of the page: {inside:?}"
    );
    // And right after it, the marker in the line again.
    let after = carets(&document, &source, TEXT.find("[]").unwrap() + 2)[0];
    assert!(
        (after.top - line.top).abs() < 6.0 && after.x > line.x,
        "{after:?}"
    );
}
