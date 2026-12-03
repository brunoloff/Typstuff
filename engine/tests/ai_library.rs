//! The AI requests compile in typstuff without an import.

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
