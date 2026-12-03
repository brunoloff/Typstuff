//! The AI requests compile in typstuff without an import, each shown as a small badge.

mod common;

use typstuff_typst::compile::compile;
use typstuff_typst::paths::project_file;
use typstuff_typst::world::{Options, Project};

#[test]
fn requests_proposals_and_questions_compile() {
    for main in [
        "Before #ai[fill this in please] after.\n",
        "Before #ai([fill this in please], [the *proposal*]) after.\n",
        "#ai-question([Is this consistent?], [Yes.], [And chapter 2?])\n",
    ] {
        let mut project = Project::new(&Options::default());
        project
            .files
            .set_text(project_file("main.typ").unwrap(), main);
        let out = compile(&mut project).expect("compiles");
        assert!(
            out.diagnostics.iter().all(|d| !d.is_error),
            "{main:?}: {:?}",
            out.diagnostics
        );
        assert!(out.document.is_some() && out.marked.is_empty(), "{main:?}");
    }
}

/// A request shows as a badge about a letter wide; the cursor in its text stands on the badge,
/// and a click on the badge lands in the request.
#[test]
fn a_request_is_a_badge_that_a_click_lands_in() {
    for (main, prompt) in [
        ("Before #ai[say hello to everyone] after.\n", "say hello"),
        (
            "Before #ai-question([Why so?], [Because.]) after.\n",
            "Why so",
        ),
    ] {
        let doc = common::compile_main(main);
        let before = doc.one("main.typ", common::at(main, "#ai") - 1);
        let after = doc.one("main.typ", common::at(main, " after") + 1);
        let width = after.x - before.x;
        assert!(
            width > 5.0 && width < 20.0,
            "{main:?}: the badge is {width} pt wide"
        );
        let inside = doc.one("main.typ", common::at(main, prompt) + 3);
        assert!(
            inside.x > before.x && inside.x < after.x,
            "{main:?}: {inside:?}"
        );
        let hit = doc
            .hit(0, before.x + width / 2.0, before.top + before.height / 2.0)
            .expect("a hit");
        let call = common::at(main, "#ai")..common::at(main, " after");
        assert!(call.contains(&hit.byte) && !hit.aside, "{main:?}: {hit:?}");
    }
}

/// A request with nothing written yet still compiles, as an empty badge.
#[test]
fn an_empty_request_compiles() {
    let doc = common::compile_main("Before #ai[] and #ai-question[] after.\n");
    assert_eq!(doc.document.pages().len(), 1);
}
