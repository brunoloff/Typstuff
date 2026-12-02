//! What references to labels read, for choosing a label by what it marks.

use peertype_typst::compile::compile;
use peertype_typst::label_reading::{LabelReading, label_readings};
use peertype_typst::paths::project_file;
use peertype_typst::world::{Options, Project};

fn readings(main: &str) -> Vec<LabelReading> {
    let mut project = Project::new(&Options::default());
    project
        .files
        .set_text(project_file("main.typ").unwrap(), main);
    let compiled = compile(&mut project).expect("the main file exists");
    let document = compiled.document.expect("compiling succeeds");
    label_readings(&project, &document)
}

fn find<'a>(all: &'a [LabelReading], name: &str) -> &'a LabelReading {
    all.iter().find(|l| l.name == name).expect(name)
}

#[test]
fn numbered_elements_read_as_their_references_do() {
    let all = readings(
        "#set heading(numbering: \"1.\")\n#set math.equation(numbering: \"(1)\")\n\
         = Intro <intro>\n$ a = b $ <first>\n$ c = d $ <second>\n\
         #figure(table[x], caption: [Spectral gaps]) <tab:gaps>\n\
         == Methods <methods>\n",
    );
    assert_eq!(find(&all, "intro").reading, "Section 1");
    assert_eq!(find(&all, "intro").text, "Intro");
    assert_eq!(find(&all, "second").reading, "Equation 2");
    assert_eq!(find(&all, "tab:gaps").reading, "Table 1");
    assert_eq!(find(&all, "tab:gaps").text, "Spectral gaps");
    assert_eq!(find(&all, "methods").reading, "Section 1.1");
    let order: Vec<_> = all.iter().map(|l| l.name.as_str()).collect();
    assert_eq!(order, ["intro", "first", "second", "tab:gaps", "methods"]);
}

#[test]
fn unnumbered_and_unreferable_elements_read_as_nothing() {
    let all = readings("= Intro <intro>\n#strong[Lemma A] <lem>\n$ x $ <eq>\n");
    assert_eq!(
        find(&all, "intro").reading,
        "",
        "headings are not numbered here"
    );
    assert_eq!(find(&all, "intro").text, "Intro");
    assert_eq!(
        find(&all, "lem").reading,
        "",
        "strong text cannot be referred to"
    );
    assert_eq!(find(&all, "eq").reading, "");
}

#[test]
fn counters_set_by_the_document_are_followed() {
    let all = readings(
        "#set math.equation(numbering: \"(1)\")\n#counter(math.equation).update(14)\n\
         $ x $ <late>\n",
    );
    // The parentheses go, as in a reference: "Equation 15".
    assert_eq!(find(&all, "late").reading, "Equation 15");
}
