//! An equation being typed, while it has an error, is shown as it last compiled.

use typstuff_typst::compile::{Compiled, compile};
use typstuff_typst::paths::project_file;
use typstuff_typst::world::{Options, Project};

fn compile_text(project: &mut Project, main: &str) -> Compiled {
    project
        .files
        .set_text(project_file("main.typ").unwrap(), main);
    compile(project).expect("the main file exists")
}

fn copy(out: &Compiled) -> String {
    out.sources["main.typ"].text().to_string()
}

fn has_error(out: &Compiled) -> bool {
    out.diagnostics.iter().any(|d| d.is_error)
}

#[test]
fn an_equation_being_typed_shows_as_it_last_compiled() {
    let mut project = Project::new(&Options::default());
    let good = compile_text(&mut project, "A set ${ i : x_i }$ here.\n");
    assert!(!has_error(&good));
    for typing in [
        "A set ${ i : x_i }su$ here.\n",
        "A set ${ i : x_i }subs$ here.\n",
    ] {
        let out = compile_text(&mut project, typing);
        assert!(has_error(&out), "{typing:?}: the error is still reported");
        assert!(out.document.is_some(), "{typing:?} is shown");
        let copy = copy(&out);
        assert!(
            copy.starts_with("A set ${ i : x_i }$#box(width: 0pt"),
            "{typing:?}: the equation as it was, the typing out of sight: {copy}"
        );
        assert!(!copy.contains("DejaVu Sans Mono"), "not as code: {copy}");
    }
    // Finished, it shows as it is.
    let done = compile_text(&mut project, "A set ${ i : x_i } union y$ here.\n");
    assert!(!has_error(&done));
    assert!(done.marked.is_empty());
}

#[test]
fn an_equation_with_no_earlier_version_shows_as_code() {
    let mut project = Project::new(&Options::default());
    let out = compile_text(&mut project, "A set $x subs$ here.\n");
    assert!(has_error(&out) && out.document.is_some());
    assert!(copy(&out).contains("DejaVu Sans Mono"), "{}", copy(&out));
}

#[test]
fn a_change_beyond_the_equation_shows_it_as_code() {
    let mut project = Project::new(&Options::default());
    compile_text(&mut project, "A set $x$ here.\n");
    // Text changed before the equation as well as in it: not the same equation for sure.
    let out = compile_text(&mut project, "One set $x subs$ here.\n");
    assert!(has_error(&out) && out.document.is_some());
    assert!(copy(&out).contains("DejaVu Sans Mono"), "{}", copy(&out));
}

#[test]
fn errors_outside_equations_still_show_as_code() {
    let mut project = Project::new(&Options::default());
    compile_text(&mut project, "Calm $x$ mind.\n");
    let out = compile_text(&mut project, "Calm $x$ mind <oops.\n");
    assert!(has_error(&out) && out.document.is_some());
    let copy = copy(&out);
    assert!(copy.starts_with("Calm $x$ mind "), "{copy}");
    assert!(copy.contains("DejaVu Sans Mono"), "{copy}");
}

#[test]
fn a_caret_in_what_is_typed_stays_on_the_equations_line() {
    let mut project = Project::new(&Options::default());
    let good = compile_text(&mut project, "The set ${ i : x_i }$ here and more words.\n");
    let here_before = {
        let source = &good.sources["main.typ"];
        let at = source.text().find("here").unwrap();
        typstuff_typst::caret::carets(good.document.as_ref().unwrap(), source, at)[0]
    };
    let out = compile_text(
        &mut project,
        "The set ${ i : x_i } subs$ here and more words.\n",
    );
    let document = out.document.as_ref().expect("shown");
    let copy = &out.sources["main.typ"];
    let caret = |needle: &str| {
        let at = copy.text().find(needle).expect(needle);
        typstuff_typst::caret::carets(document, copy, at)[0]
    };
    let typing = caret("ubs");
    let word = caret("here");
    assert!(
        (typing.top - word.top).abs() < 1.0,
        "on the line: {typing:?} vs {word:?}"
    );
    assert!(
        (word.x - here_before.x).abs() < 0.5,
        "the text after it stays: {here_before:?} -> {word:?}"
    );
    assert!(
        typing.x <= word.x && typing.x > caret("set").x,
        "at the equation: {typing:?} vs {word:?}"
    );
}
