//! A click on text a string value put on the page through code (a template's `[#title]`) lands
//! in the string as written, when exactly one string literal holds it.

use typst::syntax::Source;
use typst_layout::PagedDocument;
use typstuff_typst::compile::compile;
use typstuff_typst::glyphs::{Sources, glyphs};
use typstuff_typst::hit::position_at;
use typstuff_typst::paths::project_file;
use typstuff_typst::world::{Options, Project};

const TEMPLATE: &str = "#let framed(title: none) = block(stroke: 1pt)[#title]\n";

fn compiled(text: &str) -> (PagedDocument, Source) {
    let mut project = Project::new(&Options::default());
    project
        .files
        .set_text(project_file("main.typ").unwrap(), text);
    let compiled = compile(&mut project).expect("the main file exists");
    let source = compiled.sources["main.typ"].clone();
    (compiled.document.expect("compiling succeeds"), source)
}

/// Where a click on the left half of the shown glyph at `offset` (in the text shown by code)
/// puts the cursor.
fn click(text: &str, offset: usize) -> usize {
    let (document, source) = compiled(text);
    let mut sources = Sources::new([&source]);
    let found = glyphs(&document.pages()[0].frame, &mut sources);
    let glyph = found
        .iter()
        .find(|g| g.shown.as_ref().is_some_and(|s| s.offset == offset))
        .expect("the glyph shown by code");
    let hit = position_at(
        &document,
        &mut sources,
        0,
        glyph.left + 0.2,
        (glyph.top + glyph.bottom) / 2.0,
    )
    .unwrap();
    assert!(hit.exact, "{hit:?}");
    hit.byte
}

#[test]
fn a_click_on_a_shown_string_lands_in_the_string() {
    let text = format!("{TEMPLATE}#framed(title: \"The open problem\")\n");
    let open = text.find("open").unwrap();
    assert_eq!(click(&text, 4), open, "before the o of “open”");
}

#[test]
fn the_same_text_in_two_strings_lands_where_it_is_shown() {
    let text = format!("{TEMPLATE}#framed(title: \"Twice\")\n#let other = \"Twice\"\n");
    let shown = text.find("#title").unwrap();
    let byte = click(&text, 1);
    assert!(
        (shown..shown + "#title".len()).contains(&byte),
        "in the template, as before: {byte}"
    );
}
