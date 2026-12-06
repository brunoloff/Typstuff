//! Labels from the tree: `\label{name}` defines one; `\ref{name}`, `\cref{a,b}` and their kin
//! refer to them (`\hyperref[name]{text}` in its optional argument). Citations name
//! bibliography entries, not labels.

use std::ops::Range;

use super::cache::parsed;
use super::commands::is_reference;
use super::node::{Kind, Node};

/// A label's name where a text names it (bytes), the command naming it, and whether it is its
/// definition.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LabelUse {
    pub name: Range<usize>,
    pub command: Range<usize>,
    pub definition: bool,
}

/// Every label named in a text, in order.
pub fn label_uses(text: &str) -> Vec<LabelUse> {
    let mut out = Vec::new();
    walk(&parsed(text).children, text, &mut out);
    out
}

fn walk(nodes: &[Node], source: &str, out: &mut Vec<LabelUse>) {
    for node in nodes {
        if node.kind == Kind::Command {
            command(node, source, out);
        }
        walk(&node.children, source, out);
    }
}

fn command(node: &Node, source: &str, out: &mut Vec<LabelUse>) {
    let name = node.command_name(source).unwrap_or("");
    let definition = name == "\\label";
    let arguments: Vec<&Node> = match name {
        "\\hyperref" => node
            .children
            .iter()
            .filter(|c| c.kind == Kind::OptionalArg)
            .take(1)
            .collect(),
        _ if definition => node.groups().take(1).collect(),
        _ if is_reference(name) => node.groups().collect(),
        _ => return,
    };
    for argument in arguments {
        for name in names(source, argument.inside()) {
            out.push(LabelUse {
                name,
                command: node.range.clone(),
                definition,
            });
        }
    }
}

/// The names in an argument, split at commas (`\cref{a, b}`), trimmed.
fn names(source: &str, inside: Range<usize>) -> Vec<Range<usize>> {
    let mut out = Vec::new();
    let mut start = inside.start;
    for piece in source[inside.clone()].split(',') {
        let lead = piece.len() - piece.trim_start().len();
        let name = start + lead..start + lead + piece.trim().len();
        if !name.is_empty() {
            out.push(name);
        }
        start += piece.len() + 1;
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn definitions_and_references() {
        let text = "\\section{A}\\label{sec:a} see \\ref{sec:a}, \\cref{sec:a, fig:b} \
                    \\hyperref[sec:a]{there} \\cite{sec:a} % \\ref{sec:a}";
        let found: Vec<_> = label_uses(text)
            .into_iter()
            .map(|u| {
                (
                    &text[u.name],
                    u.definition,
                    &text[u.command.start..u.command.start + 4],
                )
            })
            .collect();
        assert_eq!(
            found,
            [
                ("sec:a", true, "\\lab"),
                ("sec:a", false, "\\ref"),
                ("sec:a", false, "\\cre"),
                ("fig:b", false, "\\cre"),
                ("sec:a", false, "\\hyp"),
            ]
        );
    }

    #[test]
    fn none_without_labels() {
        assert!(label_uses("\\label{} \\ref{ , }").is_empty());
        assert!(label_uses("").is_empty());
    }
}
