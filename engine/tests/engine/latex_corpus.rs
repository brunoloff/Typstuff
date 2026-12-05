//! LaTeX's syntax over the corpus (tests/latex): every file comes back from its tree, nothing is
//! left open, and the outline, labels, prose and language read as the documents say.

use std::path::{Path, PathBuf};
use std::time::Instant;

use typstuff_typst::latex_syntax::highlight::highlights;
use typstuff_typst::latex_syntax::labels::label_uses;
use typstuff_typst::latex_syntax::language::document_language;
use typstuff_typst::latex_syntax::outline::{EntryKind, outline};
use typstuff_typst::latex_syntax::prose::prose;
use typstuff_typst::latex_syntax::{Node, parse};

fn corpus() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../tests/latex")
}

fn read(path: &str) -> String {
    std::fs::read_to_string(corpus().join(path)).expect(path)
}

fn files(dir: &Path, out: &mut Vec<PathBuf>) {
    for entry in std::fs::read_dir(dir).expect("the corpus").flatten() {
        let path = entry.path();
        if path.is_dir() {
            files(&path, out);
        } else if path.extension().is_some_and(|e| e == "tex" || e == "sty") {
            out.push(path);
        }
    }
}

fn open_nodes(node: &Node, out: &mut usize) {
    *out += usize::from(node.unclosed);
    for child in &node.children {
        open_nodes(child, out);
    }
}

#[test]
fn every_file_comes_back_with_nothing_left_open() {
    let mut paths = Vec::new();
    files(&corpus(), &mut paths);
    assert!(paths.len() >= 12, "{paths:?}");
    for path in paths {
        let text = std::fs::read_to_string(&path).unwrap();
        let root = parse(&text);
        let joined: String = root.leaves().iter().map(|l| l.text(&text)).collect();
        assert_eq!(joined, text, "{path:?}");
        let mut open = 0;
        open_nodes(&root, &mut open);
        assert_eq!(open, 0, "{path:?}");
        let colours = highlights(&text);
        assert!(
            colours.windows(2).all(|w| w[0].end <= w[1].start),
            "{path:?}"
        );
    }
}

/// The texts of a file's entries of a kind.
fn entries(path: &str, kind: EntryKind) -> Vec<String> {
    outline(&read(path))
        .into_iter()
        .filter(|e| e.kind == kind)
        .map(|e| e.text)
        .collect()
}

#[test]
fn outlines_read_as_the_documents_say() {
    assert_eq!(
        entries("article/main.tex", EntryKind::Heading),
        ["Introduction", "Method", "Analysis", "Results"]
    );
    assert_eq!(
        entries("article/main.tex", EntryKind::Figure),
        ["A room, as the participants saw it.", "Perceived sizes."]
    );
    assert_eq!(
        entries("beamer/main.tex", EntryKind::Heading),
        [
            "",
            "Motivation",
            "Why it matters",
            "One step at a time",
            "Code",
            "A listing"
        ]
    );
    assert_eq!(
        entries("thesis/main.tex", EntryKind::Include),
        ["frontmatter", "chapters/introduction", "chapters/results"]
    );
    assert_eq!(entries("thesis/main.tex", EntryKind::Heading), ["Data"]);
    assert_eq!(
        entries("verbatim/main.tex", EntryKind::Heading),
        ["Verbatim"]
    );
    assert_eq!(entries("minted/main.tex", EntryKind::Heading), ["Minted"]);
}

#[test]
fn labels_are_defined_and_referred_to() {
    let text = read("article/main.tex");
    let uses = label_uses(&text);
    let defined: Vec<&str> = uses
        .iter()
        .filter(|u| u.definition)
        .map(|u| &text[u.name.clone()])
        .collect();
    assert_eq!(
        defined,
        [
            "sec:intro",
            "sec:method",
            "fig:room",
            "eq:model",
            "tab:results"
        ]
    );
    let referred: Vec<&str> = uses
        .iter()
        .filter(|u| !u.definition)
        .map(|u| &text[u.name.clone()])
        .collect();
    assert_eq!(
        referred,
        ["sec:method", "fig:room", "tab:results", "eq:model"]
    );
}

#[test]
fn prose_skips_what_is_not_written() {
    let text = read("verbatim/main.tex");
    let units: Vec<u16> = text.encode_utf16().collect();
    let words: Vec<String> = prose(&text)
        .iter()
        .map(|&(a, b)| String::from_utf16(&units[a..b]).unwrap())
        .collect();
    assert!(words.iter().any(|w| w == "prose"), "{words:?}");
    for left_out in ["unbalanced", "Hidden", "return", "basicstyle", "spaces"] {
        assert!(
            words.iter().all(|w| !w.contains(left_out)),
            "{left_out}: {words:?}"
        );
    }
}

#[test]
fn documents_say_their_language() {
    assert_eq!(
        document_language(&read("article/main.tex")).as_deref(),
        Some("en_GB")
    );
    assert_eq!(
        document_language(&read("thesis/main.tex")).as_deref(),
        Some("en")
    );
    assert_eq!(
        document_language(&read("xelatex/main.tex")).as_deref(),
        Some("de")
    );
    assert_eq!(document_language(&read("math/main.tex")), None);
}

#[test]
fn at_macros_are_one_control_word() {
    for path in ["makeatletter/macros.sty", "makeatletter/main.tex"] {
        let text = read(path);
        let words: Vec<String> = parse(&text)
            .leaves()
            .iter()
            .filter(|l| l.text(&text).contains('@') && l.text(&text) != "@") // the title's
            .map(|l| l.text(&text).to_owned())
            .collect();
        assert!(
            words.iter().all(|w| w.starts_with('\\')),
            "{path}: {words:?}"
        );
    }
}

/// A long document (the corpus over and over, ~1 MB) is read whole in well under a second, so
/// that reading it again after each edit needs no incremental parse.
#[test]
fn a_long_document_reads_fast() {
    let one = read("article/main.tex") + &read("math/main.tex") + &read("beamer/main.tex");
    let long = one.repeat(1_000_000 / one.len());
    let started = Instant::now();
    let colours = highlights(&long);
    let elapsed = started.elapsed();
    println!("{} KB coloured in {elapsed:?}", long.len() / 1000);
    assert!(!colours.is_empty());
    assert!(elapsed.as_millis() < 1500, "{elapsed:?}");
}
