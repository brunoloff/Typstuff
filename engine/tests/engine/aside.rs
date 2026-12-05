//! Page headers, footers and outline entries are copies of text set aside from the main text.

use typst::syntax::Source;
use typst_layout::PagedDocument;
use typstuff_typst::caret::carets;
use typstuff_typst::compile::compile;
use typstuff_typst::glyphs::{Sources, glyphs};
use typstuff_typst::hit::position_at;
use typstuff_typst::paths::project_file;
use typstuff_typst::world::{Options, Project};

// An outline on the first page; the heading's own text on the second, under a running header
// that repeats it and over a page number.
const BOOK: &str = "#set page(width: 8cm, height: 6cm, margin: 1.5cm, numbering: \"1\",\n\
    header: context { let h = query(heading); if h.len() > 0 { h.first().body } })\n\
    #outline()\n\
    #pagebreak()\n\
    = Journey\n\
    Main words.\n";

fn compiled() -> (PagedDocument, Source) {
    let mut project = Project::new(&Options::default());
    project
        .files
        .set_text(project_file("main.typ").unwrap(), BOOK);
    let compiled = compile(&mut project).expect("the main file exists");
    let source = compiled.sources["main.typ"].clone();
    (compiled.document.expect("compiling succeeds"), source)
}

#[test]
fn copies_of_a_heading_are_set_aside_and_its_own_text_is_not() {
    let (document, source) = compiled();
    let heading = BOOK.find("Journey").unwrap();
    let words = BOOK.find("Main").unwrap();
    let mut sources = Sources::new([&source]);
    let shown = |page: usize, sources: &mut Sources| {
        glyphs(&document.pages()[page].frame, sources)
            .into_iter()
            .filter(|g| g.bytes.start == heading)
            .map(|g| (g.top, g.aside))
            .collect::<Vec<_>>()
    };
    let outline = shown(0, &mut sources);
    assert!(
        !outline.is_empty() && outline.iter().all(|(_, aside)| *aside),
        "the outline: {outline:?}"
    );
    let second = shown(1, &mut sources);
    assert!(
        !second.is_empty() && second.iter().all(|(_, aside)| !*aside),
        "the heading itself: {second:?}"
    );
    let above = glyphs(&document.pages()[1].frame, &mut sources)
        .into_iter()
        .filter(|g| g.top < second[0].0)
        .collect::<Vec<_>>();
    assert!(
        !above.is_empty() && above.iter().all(|g| g.aside),
        "the running header: {above:?}"
    );
    // Below the header: the main text is not aside, nor is the heading's own line.
    let word = glyphs(&document.pages()[1].frame, &mut sources)
        .into_iter()
        .find(|g| g.bytes.start == words)
        .unwrap();
    let hit = position_at(
        &document,
        &mut sources,
        1,
        word.left + 0.5,
        (word.top + word.bottom) / 2.0,
    )
    .unwrap();
    assert!(!hit.aside && hit.byte == words, "{hit:?}");
    // The page number at the bottom is aside.
    let bottom = document.pages()[1].frame.height().to_pt() - 2.0;
    let number = position_at(&document, &mut sources, 1, 100.0, bottom);
    assert!(
        number.is_none_or(|hit| hit.aside || hit.byte != words),
        "{number:?}"
    );
}

#[test]
fn a_heading_s_caret_is_on_its_own_line_not_its_copies() {
    let (document, source) = compiled();
    let found = carets(&document, &source, BOOK.find("Journey").unwrap() + 2);
    assert_eq!(found.len(), 1, "{found:?}");
    assert_eq!(found[0].page, 1);
    assert!(found[0].top > 30.0, "below the header: {found:?}");
}
