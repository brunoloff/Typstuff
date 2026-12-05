//! The parser's tree: lossless, and shaped as LaTeX reads.

use super::{Kind, Node, parse};

/// The leaves in order are the text again, and each node covers its children.
pub fn assert_lossless(text: &str) {
    let root = parse(text);
    let joined: String = root.leaves().iter().map(|l| l.text(text)).collect();
    assert_eq!(joined, text);
    check_ranges(&root);
}

fn check_ranges(node: &Node) {
    let mut at = node.range.start;
    for child in &node.children {
        assert_eq!(child.range.start, at, "{node:?}");
        at = child.range.end;
        check_ranges(child);
    }
    if !node.children.is_empty() {
        assert_eq!(at, node.range.end, "{node:?}");
    }
}

/// The first node of a kind, depth first.
pub fn find(node: &Node, kind: Kind) -> Option<&Node> {
    if node.kind == kind {
        return Some(node);
    }
    node.children.iter().find_map(|c| find(c, kind))
}

#[test]
fn every_text_comes_back() {
    for text in [
        "",
        "plain words",
        "\\section*[Short]{A \\emph{long} title}\\label{sec:a}",
        "{unclosed \\textbf{x",
        "} stray ] closers $",
        "$a^2$ $$b_1$$ \\(c\\) \\[d\\]",
        "\\begin{itemize}\n\\item one\n\\end{itemize}",
        "\\begin{verbatim}\n\\x{ % not a comment\n\\end{verbatim}",
        "\\verb|\\x{| and \\verb*+y+ and \\lstinline{z} and \\verb|open",
        "\\makeatletter\\a@b\\makeatother\\c@d",
        "% comment\r\nline\\\\[2pt] & ~ #1 ü😀\\",
        "\\begin{unclosed} body",
    ] {
        assert_lossless(text);
    }
}

#[test]
fn commands_take_their_arguments() {
    let text = "\\section*[Short]{Title} after";
    let root = parse(text);
    let command = &root.children[0];
    assert_eq!(command.kind, Kind::Command);
    assert_eq!(command.command_name(text), Some("\\section"));
    assert!(command.is_starred());
    assert_eq!(command.children[2].kind, Kind::OptionalArg);
    assert_eq!(&text[command.groups().next().unwrap().inside()], "Title");
    assert_eq!(command.text(text), "\\section*[Short]{Title}");
}

#[test]
fn delimiters_are_not_optional_arguments() {
    let text = "$\\left[ x \\right]$";
    let root = parse(text);
    assert!(find(&root, Kind::OptionalArg).is_none());
}

#[test]
fn environments_nest_with_their_names() {
    let text = "\\begin{figure}[h]\\begin{center}x\\end{center}\\caption{C}\\end{figure}";
    let root = parse(text);
    let figure = &root.children[0];
    assert_eq!(figure.kind, Kind::Environment);
    assert_eq!(figure.environment_name(text), Some("figure"));
    assert!(!figure.unclosed);
    let inner = find(&figure.children[1], Kind::Environment).unwrap();
    assert_eq!(inner.environment_name(text), Some("center"));
}

#[test]
fn math_in_every_delimiter() {
    for (text, kind) in [
        ("$x$", Kind::InlineMath),
        ("\\(x\\)", Kind::InlineMath),
        ("$$x$$", Kind::DisplayMath),
        ("\\[x\\]", Kind::DisplayMath),
        ("\\begin{align*}x&=1\\end{align*}", Kind::MathEnvironment),
    ] {
        let root = parse(text);
        assert_eq!(root.children[0].kind, kind, "{text}");
        assert!(!root.children[0].unclosed, "{text}");
    }
}

#[test]
fn open_math_ends_at_a_blank_line() {
    let text = "a $x\n\nnext paragraph";
    let root = parse(text);
    let math = find(&root, Kind::InlineMath).unwrap();
    assert!(math.unclosed);
    assert_eq!(math.text(text), "$x");
}

#[test]
fn verbatim_is_text_as_it_is() {
    let text = "\\begin{lstlisting}[language=C]\n{ $ \\x\n\\end{lstlisting}";
    let root = parse(text);
    let body = find(&root, Kind::Verbatim).unwrap();
    assert_eq!(body.text(text), "\n{ $ \\x\n");
    assert!(find(&root, Kind::InlineMath).is_none());
    let verb = parse("\\verb|{$|");
    assert_eq!(verb.children[0].kind, Kind::Verb);
}

#[test]
fn at_letters_after_makeatletter_and_in_packages() {
    let text = "\\makeatletter\\a@b\\makeatother\\c@d";
    let names: Vec<_> = parse(text)
        .leaves()
        .iter()
        .filter(|l| l.kind == Kind::ControlWord)
        .map(|l| l.text(text).to_owned())
        .collect();
    assert_eq!(names, ["\\makeatletter", "\\a@b", "\\makeatother", "\\c"]);
    let package = "\\ProvidesPackage{p}\\x@y";
    assert!(
        parse(package)
            .leaves()
            .iter()
            .any(|l| l.text(package) == "\\x@y")
    );
}

#[test]
fn unclosed_groups_and_environments_say_so() {
    let root = parse("{a \\begin{itemize} b");
    let group = &root.children[0];
    assert!(group.unclosed);
    assert!(find(group, Kind::Environment).unwrap().unclosed);
}
