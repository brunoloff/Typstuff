//! What surrounds a position of a text, for the pages' editing: the math it is in (for the math
//! lens), the link (for the link card), the commands and environments around it (for the dock's
//! path), and the labelled environment it is in with its `\label`.

use std::ops::Range;

use super::cache::parsed;
use super::commands::section_rank;
use super::context::descend;
use super::node::{Kind, Node};

/// Math around a position: all of it, its inside (without its delimiters, `\begin` and `\end`),
/// and whether it is displayed.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Math {
    pub range: Range<usize>,
    pub inside: Range<usize>,
    pub block: bool,
}

/// A link around a position: `\href{target}{body}`, `\url{target}`, or
/// `\hyperref[label]{body}` (its target a label).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Link {
    pub range: Range<usize>,
    pub target: Range<usize>,
    pub body: Option<Range<usize>>,
    pub label: bool,
}

/// A command (`\href`) or an environment (`figure`) around a position, and its arguments: each
/// `{…}` or `[…]` (whether optional), all of it and its inside.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Call {
    pub name: String,
    pub range: Range<usize>,
    pub environment: bool,
    pub arguments: Vec<Argument>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Argument {
    pub range: Range<usize>,
    pub inside: Range<usize>,
    pub optional: bool,
}

/// An environment that can be labelled ("equation" for math, else its name), its `\label`'s
/// name if it has one, and where a `\label` goes (before its `\end`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Labelled {
    pub kind: String,
    pub range: Range<usize>,
    pub label: Option<Range<usize>>,
    pub insert: usize,
}

#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct Around {
    pub math: Option<Math>,
    pub link: Option<Link>,
    /// Innermost first.
    pub calls: Vec<Call>,
    pub labelled: Option<Labelled>,
}

pub fn around(text: &str, at: usize) -> Around {
    let root = parsed(text);
    let mut path = Vec::new();
    descend(&root, at, &mut path);
    let mut found = Around::default();
    for node in path.iter().rev() {
        match node.kind {
            Kind::InlineMath | Kind::DisplayMath | Kind::MathEnvironment => {
                found.math.get_or_insert_with(|| math(node));
            }
            Kind::Command => {
                let name = node.command_name(text).unwrap_or("");
                if found.link.is_none() {
                    found.link = link(node, name);
                }
                if name != "\\begin" && name != "\\end" {
                    found.calls.push(call(node, name.to_owned(), false));
                }
                if found.labelled.is_none() && section_rank(name).is_some() {
                    found.labelled = Some(heading(node, text));
                }
            }
            _ => {}
        }
        if let Some(name) = node.environment_name(text) {
            found.calls.push(call(node, name.to_owned(), true));
            if found.labelled.is_none() && labellable(node, name) {
                found.labelled = Some(labelled(node, name, text));
            }
        }
    }
    found
}

fn call(node: &Node, name: String, environment: bool) -> Call {
    let arguments = if environment {
        &[][..]
    } else {
        &node.children[..]
    };
    Call {
        name,
        range: node.range.clone(),
        environment,
        arguments: arguments
            .iter()
            .filter(|c| matches!(c.kind, Kind::Group | Kind::OptionalArg))
            .map(|c| Argument {
                range: c.range.clone(),
                inside: c.inside(),
                optional: c.kind == Kind::OptionalArg,
            })
            .collect(),
    }
}

/// A math node's inside: between its delimiters (or its `\begin` and `\end`).
fn math(node: &Node) -> Math {
    let first = node
        .children
        .first()
        .map_or(node.range.start, |c| c.range.end);
    let last = if node.unclosed || node.children.len() < 2 {
        node.range.end
    } else {
        node.children
            .last()
            .map_or(node.range.end, |c| c.range.start)
    };
    Math {
        range: node.range.clone(),
        inside: first..last.max(first),
        block: node.kind != Kind::InlineMath,
    }
}

fn link(node: &Node, name: &str) -> Option<Link> {
    let mut groups = node.groups();
    let (target, body, label) = match name {
        "\\href" => (
            groups.next()?.inside(),
            groups.next().map(Node::inside),
            false,
        ),
        "\\url" => (groups.next()?.inside(), None, false),
        "\\hyperref" => {
            let optional = node.children.iter().find(|c| c.kind == Kind::OptionalArg)?;
            (optional.inside(), groups.next().map(Node::inside), true)
        }
        _ => return None,
    };
    Some(Link {
        range: node.range.clone(),
        target,
        body,
        label,
    })
}

fn labellable(node: &Node, name: &str) -> bool {
    node.kind == Kind::MathEnvironment || matches!(name, "figure" | "table")
}

fn labelled(node: &Node, name: &str, text: &str) -> Labelled {
    let kind = if node.kind == Kind::MathEnvironment {
        "equation".to_owned()
    } else {
        name.to_owned()
    };
    let closed = !node.unclosed && node.children.len() > 1;
    let insert = if closed {
        node.children
            .last()
            .map_or(node.range.end, |c| c.range.start)
    } else {
        node.range.end
    };
    Labelled {
        kind,
        range: node.range.clone(),
        label: label_in(node, text),
        insert,
    }
}

/// A heading command (`\section{…}`) as labelled: its `\label{…}` right after it, where one goes.
fn heading(node: &Node, text: &str) -> Labelled {
    let end = node.range.end;
    let after = &text[end..];
    let skipped = after.len() - after.trim_start_matches([' ', '\t']).len();
    let label = after[skipped..]
        .strip_prefix("\\label{")
        .and_then(|rest| rest.find('}'))
        .map(|close| end + skipped + "\\label{".len()..end + skipped + "\\label{".len() + close);
    Labelled {
        kind: "heading".to_owned(),
        range: node.range.clone(),
        label,
        insert: end,
    }
}

/// The name of the first `\label{…}` under a node.
fn label_in(node: &Node, text: &str) -> Option<Range<usize>> {
    for child in &node.children {
        if child.kind == Kind::Command && child.command_name(text) == Some("\\label") {
            return child.groups().next().map(Node::inside);
        }
        if let Some(found) = label_in(child, text) {
            return Some(found);
        }
    }
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    fn at(text: &str, needle: &str) -> usize {
        text.find(needle).unwrap() + 1
    }

    #[test]
    fn math_and_its_inside() {
        let text = "a $x+1$ b \\(y\\) \\[z\\] \\begin{align}w\\label{eq:w}\\end{align}";
        let inline = around(text, at(text, "x+1")).math.unwrap();
        assert_eq!((&text[inline.inside.clone()], inline.block), ("x+1", false));
        assert_eq!(&text[inline.range], "$x+1$");
        assert_eq!(
            &text[around(text, at(text, "y\\)")).math.unwrap().inside],
            "y"
        );
        let display = around(text, at(text, "z\\]")).math.unwrap();
        assert_eq!((&text[display.inside], display.block), ("z", true));
        let align = around(text, at(text, "w\\label")).math.unwrap();
        assert_eq!(&text[align.inside], "w\\label{eq:w}");
        assert_eq!(around(text, 1).math, None);
    }

    #[test]
    fn links() {
        let text = "\\href{https://a.org}{the site} \\url{b.org} \\hyperref[sec:a]{that}";
        let href = around(text, at(text, "the site")).link.unwrap();
        assert_eq!(&text[href.target], "https://a.org");
        assert_eq!(&text[href.body.unwrap()], "the site");
        let url = around(text, at(text, "b.org")).link.unwrap();
        assert_eq!((url.body, url.label), (None, false));
        let label = around(text, at(text, "that")).link.unwrap();
        assert_eq!((&text[label.target], label.label), ("sec:a", true));
    }

    #[test]
    fn calls_and_the_labelled_environment() {
        let text = "\\begin{figure}\\caption{A \\emph{b}}\\label{fig:a}\\end{figure}";
        let found = around(text, at(text, "b}"));
        let names: Vec<&str> = found.calls.iter().map(|c| c.name.as_str()).collect();
        assert_eq!(names, ["\\emph", "\\caption", "figure"]);
        let labelled = found.labelled.unwrap();
        assert_eq!(labelled.kind, "figure");
        assert_eq!(&text[labelled.label.unwrap()], "fig:a");
        assert_eq!(labelled.insert, text.find("\\end{figure}").unwrap());
        let eq = "\\begin{equation}x\\end{equation}";
        let bare = around(eq, at(eq, "x")).labelled.unwrap();
        assert_eq!((bare.kind.as_str(), bare.label), ("equation", None));
    }

    #[test]
    fn a_heading_is_labelled_by_the_label_after_it() {
        let text = "\\section{Intro} \\label{sec:intro}\nText. \\subsection{Bare}";
        let labelled = around(text, 3).labelled.unwrap();
        assert_eq!(labelled.kind, "heading");
        assert_eq!(&text[labelled.label.unwrap()], "sec:intro");
        let bare = around(text, text.find("Bare").unwrap()).labelled.unwrap();
        assert_eq!((bare.label, bare.insert), (None, text.len()));
    }
}
