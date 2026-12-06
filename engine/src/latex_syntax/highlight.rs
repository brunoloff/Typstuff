//! Colours from the tree: typstuff's highlight tags for LaTeX's leaves, in UTF-16.

use super::cache::parsed;
use super::commands::{is_citation, is_keyword, is_reference, section_rank};
use super::node::{Kind, Node};
use super::utf16::Utf16;
use crate::highlight::{Highlight, HighlightTag as Tag};

/// The tagged ranges of a text, in order, without overlaps.
pub fn highlights(text: &str) -> Vec<Highlight> {
    let root = parsed(text);
    let mut walk = Walk {
        source: text,
        utf16: Utf16::new(text),
        out: Vec::new(),
    };
    walk.children(&root.children, None, false);
    walk.out
}

struct Walk<'a> {
    source: &'a str,
    utf16: Utf16,
    out: Vec<Highlight>,
}

impl Walk<'_> {
    fn children(&mut self, nodes: &[Node], inherited: Option<Tag>, math: bool) {
        for node in nodes {
            self.node(node, inherited, math);
        }
    }

    fn node(&mut self, node: &Node, inherited: Option<Tag>, math: bool) {
        match node.kind {
            Kind::Command => self.command(node, inherited, math),
            Kind::Group | Kind::OptionalArg => {
                self.delimited(node, Tag::Punctuation, inherited, math)
            }
            Kind::InlineMath | Kind::DisplayMath => {
                self.delimited(node, Tag::MathDelimiter, None, true)
            }
            Kind::Environment | Kind::MathEnvironment => self.environment(node, inherited, math),
            _ if node.is_leaf() => self.leaf(node, inherited, math),
            _ => self.children(&node.children, inherited, math),
        }
    }

    /// Its delimiters in `tag` (the opener an error when it is never closed), its inside in
    /// the tag around it.
    fn delimited(&mut self, node: &Node, tag: Tag, inherited: Option<Tag>, math: bool) {
        let last = node.children.len().saturating_sub(1);
        for (i, child) in node.children.iter().enumerate() {
            let delimiter = i == 0 || (i == last && !node.unclosed);
            if delimiter && child.is_leaf() {
                let own = if i == 0 && node.unclosed {
                    Tag::Error
                } else {
                    tag
                };
                self.push(child, own);
            } else {
                self.node(child, inherited, math);
            }
        }
    }

    /// Its `\begin` and `\end` as keywords (the `\begin` an error when it is never ended),
    /// its body in math for a math environment.
    fn environment(&mut self, node: &Node, inherited: Option<Tag>, math: bool) {
        let in_math = math || node.kind == Kind::MathEnvironment;
        let last = node.children.len().saturating_sub(1);
        for (i, child) in node.children.iter().enumerate() {
            let boundary = i == 0 || (i == last && !node.unclosed);
            if i == 0 && node.unclosed {
                self.push(&child.children[0], Tag::Error);
                self.children(&child.children[1..], Some(Tag::Keyword), math);
            } else {
                self.node(child, inherited, if boundary { math } else { in_math });
            }
        }
    }

    fn command(&mut self, node: &Node, inherited: Option<Tag>, math: bool) {
        let name = node.command_name(self.source).unwrap_or("");
        let own = if is_keyword(name) {
            Tag::Keyword
        } else if name == "\\\\" {
            Tag::Escape
        } else {
            Tag::Function
        };
        let arguments = argument_tag(name).or(inherited);
        for (i, child) in node.children.iter().enumerate() {
            match child.kind {
                Kind::ControlWord | Kind::ControlSymbol | Kind::Star if i < 2 => {
                    self.push(child, own)
                }
                Kind::Group if name == "\\href" && i > 1 => self.node(child, inherited, math),
                _ => self.node(child, arguments, math),
            }
        }
    }

    fn leaf(&mut self, node: &Node, inherited: Option<Tag>, math: bool) {
        let tag = match node.kind {
            Kind::Comment => Some(Tag::Comment),
            Kind::Verb | Kind::Verbatim => Some(Tag::Raw),
            Kind::ControlWord => Some(Tag::Function),
            Kind::ControlSymbol => Some(Tag::Escape),
            Kind::Tilde => Some(Tag::Escape),
            Kind::Parameter => Some(Tag::Interpolated),
            Kind::Dollar | Kind::DoubleDollar => Some(Tag::Error), // a closer without an opener
            Kind::Caret | Kind::Underscore | Kind::Ampersand if math => Some(Tag::MathOperator),
            Kind::Ampersand => Some(Tag::Punctuation),
            Kind::RBrace => Some(Tag::Error),
            _ => inherited,
        };
        if let Some(tag) = tag {
            self.push(node, tag);
        }
    }

    fn push(&mut self, node: &Node, tag: Tag) {
        let start = self.utf16.at(node.range.start);
        let end = self.utf16.at(node.range.end);
        if end > start {
            self.out.push(Highlight { start, end, tag });
        }
    }
}

/// The tag of a command's arguments' text: a section's title is a heading, `\label`'s a label.
fn argument_tag(name: &str) -> Option<Tag> {
    if section_rank(name).is_some() || name == "\\title" {
        return Some(Tag::Heading);
    }
    Some(match name {
        "\\textbf" => Tag::Strong,
        "\\emph" | "\\textit" | "\\textsl" => Tag::Emphasis,
        "\\label" => Tag::Label,
        "\\url" | "\\href" => Tag::Link,
        "\\begin" | "\\end" => Tag::Keyword,
        _ if is_reference(name) || is_citation(name) => Tag::Reference,
        _ => return None,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    /// The tag covering the UTF-16 unit at `needle`'s first character.
    fn tag_at(text: &str, needle: &str) -> Option<Tag> {
        let unit = text[..text.find(needle).expect(needle)]
            .encode_utf16()
            .count();
        highlights(text)
            .into_iter()
            .find(|h| h.start <= unit && unit < h.end)
            .map(|h| h.tag)
    }

    #[test]
    fn colours_latex_as_editors_do() {
        let text = "\\documentclass{article}% ü\n\\section{Intro}\\label{sec:a}\n\\textbf{bold} \
                    \\emph{it} see \\ref{sec:a} \\cite{key} \\url{x.org} \\% $a^2$ \\verb|v| #1 plain";
        assert_eq!(tag_at(text, "\\documentclass"), Some(Tag::Keyword));
        assert_eq!(tag_at(text, "% ü"), Some(Tag::Comment));
        assert_eq!(tag_at(text, "\\section"), Some(Tag::Function));
        assert_eq!(tag_at(text, "Intro"), Some(Tag::Heading));
        assert_eq!(tag_at(text, "sec:a}\n"), Some(Tag::Label));
        assert_eq!(tag_at(text, "bold"), Some(Tag::Strong));
        assert_eq!(tag_at(text, "it}"), Some(Tag::Emphasis));
        assert_eq!(tag_at(text, "sec:a} \\cite"), Some(Tag::Reference));
        assert_eq!(tag_at(text, "key"), Some(Tag::Reference));
        assert_eq!(tag_at(text, "x.org"), Some(Tag::Link));
        assert_eq!(tag_at(text, "\\%"), Some(Tag::Escape));
        assert_eq!(tag_at(text, "$a"), Some(Tag::MathDelimiter));
        assert_eq!(tag_at(text, "^2"), Some(Tag::MathOperator));
        assert_eq!(tag_at(text, "\\verb"), Some(Tag::Raw));
        assert_eq!(tag_at(text, "#1"), Some(Tag::Interpolated));
        assert_eq!(tag_at(text, "plain"), None);
    }

    #[test]
    fn environments_and_slips() {
        let text = "\\begin{itemize}\\item x\\end{itemize} \\input{a_b} } {open \\begin{align}\\frac{x}{y}_1";
        assert_eq!(tag_at(text, "\\begin"), Some(Tag::Keyword));
        assert_eq!(tag_at(text, "itemize}\\item"), Some(Tag::Keyword));
        assert_eq!(tag_at(text, "\\item"), Some(Tag::Function));
        assert_eq!(tag_at(text, "_b"), None, "a file name's underscore");
        assert_eq!(
            tag_at(text, "_1"),
            Some(Tag::MathOperator),
            "math in an environment, after a command"
        );
        assert_eq!(tag_at(text, "} {"), Some(Tag::Error));
        assert_eq!(tag_at(text, "{open"), Some(Tag::Error));
    }

    #[test]
    fn highlights_are_in_order_without_overlaps() {
        let text = "\\section*[S]{T \\emph{e}} $x_{1}$ \\begin{align}a&=b\\end{align}";
        let found = highlights(text);
        assert!(
            found.windows(2).all(|w| w[0].end <= w[1].start),
            "{found:?}"
        );
        assert!(highlights("").is_empty());
    }
}
