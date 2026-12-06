//! What a text defines: commands (`\newcommand`, `\renewcommand`, `\providecommand`, `\def`,
//! `\DeclareMathOperator`, `\let`), environments (`\newenvironment`) and theorem-like
//! environments (`\newtheorem`), for completion and going to a definition.

use std::ops::Range;

use super::cache::parsed;
use super::node::{Kind, Node};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Defines {
    Command,
    Environment,
}

/// A definition: what it defines, its name (`\foo`, or `theorem`), the name's range and the
/// whole definition's (bytes), how many arguments it takes, and a line saying what it is
/// (`Theorem` for `\newtheorem{theorem}{Theorem}`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Definition {
    pub defines: Defines,
    pub name: String,
    pub name_range: Range<usize>,
    pub range: Range<usize>,
    pub arguments: usize,
    pub detail: String,
}

/// Every definition of a text, in order.
pub fn definitions(text: &str) -> Vec<Definition> {
    let mut out = Vec::new();
    walk(&parsed(text).children, text, &mut out);
    out
}

fn walk(nodes: &[Node], source: &str, out: &mut Vec<Definition>) {
    for (i, node) in nodes.iter().enumerate() {
        if node.kind == Kind::Command
            && let Some(found) = definition(node, nodes.get(i + 1), source)
        {
            out.push(found);
        }
        walk(&node.children, source, out);
    }
}

fn definition(node: &Node, next: Option<&Node>, source: &str) -> Option<Definition> {
    let command = node.command_name(source)?;
    let defines = match command {
        "\\newcommand"
        | "\\renewcommand"
        | "\\providecommand"
        | "\\DeclareMathOperator"
        | "\\DeclareRobustCommand"
        | "\\def"
        | "\\gdef"
        | "\\edef"
        | "\\let" => Defines::Command,
        "\\newenvironment" | "\\renewenvironment" | "\\newtheorem" => Defines::Environment,
        _ => return None,
    };
    let mut groups = node.groups();
    // \newcommand{\foo}…, else \newcommand\foo… and \def\foo…: the name is the command after.
    let (name_range, holder) = match groups.next() {
        Some(group) => (trimmed(source, group.inside()), node),
        None => {
            let after = next.filter(|n| n.kind == Kind::Command)?;
            (after.children.first()?.range.clone(), after)
        }
    };
    let name = source[name_range.clone()].to_owned();
    if name.is_empty() || (defines == Defines::Command) != name.starts_with('\\') {
        return None;
    }
    let detail = match command {
        "\\newtheorem" => holder
            .groups()
            .nth(1)
            .map(|g| source[g.inside()].trim().to_owned()),
        "\\DeclareMathOperator" => holder
            .groups()
            .nth(1)
            .map(|g| source[g.inside()].trim().to_owned()),
        _ => None,
    };
    Some(Definition {
        defines,
        name,
        name_range,
        range: node.range.start..holder.range.end.max(node.range.end),
        arguments: argument_count(holder, source),
        detail: detail.unwrap_or_else(|| format!("Defined by {command}")),
    })
}

/// A range without the white space at its ends.
fn trimmed(source: &str, range: Range<usize>) -> Range<usize> {
    let text = &source[range.clone()];
    let start = range.start + (text.len() - text.trim_start().len());
    start..(start + text.trim().len())
}

/// The `[n]` of `\newcommand{\foo}[n]`; 0 without one.
fn argument_count(node: &Node, source: &str) -> usize {
    node.children
        .iter()
        .find(|c| c.kind == Kind::OptionalArg)
        .and_then(|o| source[o.inside()].trim().parse().ok())
        .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn commands_environments_and_theorems() {
        let text = "\\newcommand{\\R}{\\mathbb{R}}\n\\newcommand\\pair[2]{(#1,#2)}\n\
                    \\def\\eps{\\varepsilon}\n\\DeclareMathOperator{\\rank}{rank}\n\
                    \\newenvironment{note}{}{}\n\\newtheorem{lemma}{Lemma}";
        let found = definitions(text);
        let names: Vec<&str> = found.iter().map(|d| d.name.as_str()).collect();
        assert_eq!(names, ["\\R", "\\pair", "\\eps", "\\rank", "note", "lemma"]);
        assert_eq!(found[1].arguments, 2);
        assert_eq!(&text[found[0].name_range.clone()], "\\R");
        assert_eq!(found[3].detail, "rank");
        assert_eq!(found[5].defines, Defines::Environment);
        assert_eq!(found[5].detail, "Lemma");
        assert!(
            found[2].range.end > found[2].name_range.end,
            "the definition's whole range"
        );
    }

    #[test]
    fn not_a_definition() {
        assert!(definitions("\\newcommand{}{x} \\section{A}").is_empty());
    }
}
