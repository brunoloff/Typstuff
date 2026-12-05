//! Text read out of the tree: what a title reads as, and key=value lists.

use std::ops::Range;

use super::node::{Kind, Node};

/// What a piece of LaTeX reads as, for an outline: its words, the text of commands' `{...}`
/// arguments, special characters' escapes as the characters, and math as written; comments,
/// optional arguments and commands without arguments left out. Spaces are collapsed.
pub fn plain(nodes: &[Node], source: &str) -> String {
    let mut out = String::new();
    for node in nodes {
        append_plain(node, source, &mut out);
    }
    out.split_whitespace().collect::<Vec<_>>().join(" ")
}

fn append_plain(node: &Node, source: &str, out: &mut String) {
    let text = node.text(source);
    match node.kind {
        Kind::Text | Kind::Verb => out.push_str(text),
        Kind::Space | Kind::Newline | Kind::Tilde => out.push(' '),
        Kind::ControlSymbol => out.push_str(escaped(text)),
        Kind::InlineMath | Kind::DisplayMath => out.push_str(text),
        Kind::Group => {
            for child in node.inner_children() {
                append_plain(child, source, out);
            }
        }
        Kind::Command => {
            for group in node.groups() {
                append_plain(group, source, out);
            }
        }
        _ => {}
    }
}

/// What a control symbol shows: `\%` a %, `\\` and `\,` a space.
fn escaped(symbol: &str) -> &str {
    match symbol {
        "\\%" | "\\&" | "\\$" | "\\#" | "\\_" | "\\{" | "\\}" => &symbol[1..],
        _ => " ",
    }
}

/// One item of a key=value list: its key, and its value when it has one (`key=value`), as
/// byte ranges, trimmed.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct KeyValue {
    pub key: Range<usize>,
    pub value: Option<Range<usize>>,
}

/// The items of a key=value list in `range` of the source (`a4paper, margin=2cm`), split at the
/// commas outside braces.
pub fn key_values(source: &str, range: Range<usize>) -> Vec<KeyValue> {
    let mut items = Vec::new();
    let mut depth = 0usize;
    let mut start = range.start;
    for (i, c) in source[range.clone()].char_indices() {
        match c {
            '{' => depth += 1,
            '}' => depth = depth.saturating_sub(1),
            ',' if depth == 0 => {
                items.extend(key_value(source, start..range.start + i));
                start = range.start + i + 1;
            }
            _ => {}
        }
    }
    items.extend(key_value(source, start..range.end));
    items
}

fn key_value(source: &str, range: Range<usize>) -> Option<KeyValue> {
    let item = &source[range.clone()];
    let trimmed = |r: Range<usize>| {
        let piece = &source[r.clone()];
        let start = r.start + (piece.len() - piece.trim_start().len());
        start..start + piece.trim().len()
    };
    let key_value = match item.find('=') {
        Some(i) => KeyValue {
            key: trimmed(range.start..range.start + i),
            value: Some(trimmed(range.start + i + 1..range.end)),
        },
        None => KeyValue {
            key: trimmed(range),
            value: None,
        },
    };
    (!key_value.key.is_empty()).then_some(key_value)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::latex_syntax::parse;

    fn title(text: &str) -> String {
        let root = parse(text);
        plain(&root.children, text)
    }

    #[test]
    fn titles_read_as_their_words() {
        assert_eq!(title("The \\emph{big}  idea"), "The big idea");
        assert_eq!(
            title("Costs \\& gains~at $x^2$ % note"),
            "Costs & gains at $x^2$"
        );
        assert_eq!(title("A\\footnote[2]{B} \\LaTeX{} C"), "AB C");
    }

    #[test]
    fn key_value_lists_split_at_top_level_commas() {
        let text = " a4paper, margin = 2cm ,font={a,b},,";
        let items = key_values(text, 0..text.len());
        let read: Vec<_> = items
            .iter()
            .map(|kv| (&text[kv.key.clone()], kv.value.clone().map(|v| &text[v])))
            .collect();
        assert_eq!(
            read,
            [
                ("a4paper", None),
                ("margin", Some("2cm")),
                ("font", Some("{a,b}"))
            ]
        );
    }
}
