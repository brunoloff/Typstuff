//! A document that does not compile is shown with its errors as code.

use typstuff_typst::compile::compile;
use typstuff_typst::paths::project_file;
use typstuff_typst::shown_errors::{mark, real_byte};
use typstuff_typst::world::{Options, Project};

fn compiled(main: &str) -> (Project, typstuff_typst::compile::Compiled) {
    let mut project = Project::new(&Options::default());
    project
        .files
        .set_text(project_file("main.typ").unwrap(), main);
    let compiled = compile(&mut project).expect("the main file exists");
    (project, compiled)
}

#[test]
fn errors_become_marked_code_and_the_rest_compiles() {
    for main in [
        "Breathing calmly, the mind <settles over time.\n",
        "Before #mantra(\"a\\\"b\")[Om] after.\n",
        "The ratio $a/b of the two.\n",
        "A lone # here.\n",
        "#set heading(numbering: \"1.\")\nSee @nowhere, and me@example.com.\n",
    ] {
        let (project, out) = compiled(main);
        assert!(
            out.diagnostics.iter().any(|d| d.is_error),
            "{main:?} has an error"
        );
        assert!(
            out.document.is_some(),
            "{main:?} is shown anyway: {:?}",
            out.diagnostics
        );
        let copy = out.sources["main.typ"].text().to_string();
        assert!(copy.contains("DejaVu Sans Mono"), "{copy}");
        assert!(!out.marked["main.typ"].is_empty());
        // The project's own text is untouched.
        let id = project_file("main.typ").unwrap();
        assert_eq!(project.files.source(id).unwrap().text(), main);
    }
}

#[test]
fn a_document_that_compiles_is_left_as_it_is() {
    let (_, out) = compiled("All fine.\n");
    assert!(out.marked.is_empty());
    assert_eq!(out.sources["main.typ"].text(), "All fine.\n");
}

#[test]
// One range to mark, not a range of indices.
#[allow(clippy::single_range_in_vec_init)]
fn only_insertions_so_every_real_place_has_its_place_in_the_copy() {
    let text = "ab\"c\\d <ef";
    let (copy, made) = mark(text, &[1..6]);
    assert!(copy.starts_with('a') && copy.ends_with(" <ef"));
    assert!(copy.contains("\\\"c\\\\d"), "punctuation escaped: {copy}");
    // Without what was inserted, the copy is the real text.
    let mut back = String::new();
    for (byte, c) in copy.char_indices() {
        if real_byte(&made, byte).is_some() {
            back.push(c);
        }
    }
    assert_eq!(back, text);
    assert_eq!(real_byte(&made, 0), Some(0));
    assert_eq!(real_byte(&made, copy.len() - 1), Some(text.len() - 1));
}
