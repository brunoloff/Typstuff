//! Syntax highlighting: typstuff's tags for ranges of a text, in UTF-16. Typst's are mapped to
//! them; LaTeX's syntax tree (crate::latex_syntax) gives them directly.

use typst::syntax::{LinkedNode, SyntaxKind, SyntaxNode, Tag, highlight, parse};

/// One kind of syntax, whatever the language; PT_TAG_*'s order.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum HighlightTag {
    Comment,
    Punctuation,
    Escape,
    Strong,
    Emphasis,
    Link,
    Raw,
    Label,
    Reference,
    Heading,
    ListMarker,
    ListTerm,
    MathDelimiter,
    MathOperator,
    MathGrouping,
    Keyword,
    Operator,
    Number,
    String,
    Function,
    Interpolated,
    Error,
}

impl From<Tag> for HighlightTag {
    fn from(tag: Tag) -> Self {
        match tag {
            Tag::Comment => Self::Comment,
            Tag::Punctuation => Self::Punctuation,
            Tag::Escape => Self::Escape,
            Tag::Strong => Self::Strong,
            Tag::Emph => Self::Emphasis,
            Tag::Link => Self::Link,
            Tag::Raw => Self::Raw,
            Tag::Label => Self::Label,
            Tag::Ref => Self::Reference,
            Tag::Heading => Self::Heading,
            Tag::ListMarker => Self::ListMarker,
            Tag::ListTerm => Self::ListTerm,
            Tag::MathDelimiter => Self::MathDelimiter,
            Tag::MathOperator => Self::MathOperator,
            Tag::MathGroupingParens => Self::MathGrouping,
            Tag::Keyword => Self::Keyword,
            Tag::Operator => Self::Operator,
            Tag::Number => Self::Number,
            Tag::String => Self::String,
            Tag::Function => Self::Function,
            Tag::Interpolated => Self::Interpolated,
            Tag::Error => Self::Error,
        }
    }
}

/// A highlighted UTF-16 range.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Highlight {
    pub start: usize,
    pub end: usize,
    pub tag: HighlightTag,
}

/// Parses a text and tags its leaves, in order and without overlaps.
///
/// Typst tags some inner nodes rather than leaves (a heading, strong text): a leaf without a
/// tag of its own takes the innermost tag around it, as in Typst's HTML highlighting.
pub fn highlights(text: &str) -> Vec<Highlight> {
    let root = parse(text);
    let mut out = Vec::new();
    let mut position = 0;
    walk(&LinkedNode::new(&root), None, &mut position, &mut out);
    out
}

/// Visits a node's leaves; `position` is the UTF-16 offset of the next leaf.
fn walk(node: &LinkedNode, inherited: Option<Tag>, position: &mut usize, out: &mut Vec<Highlight>) {
    let tag = highlight(node).or(inherited);
    if node.get().children().len() == 0 {
        let start = *position;
        *position += node.leaf_text().encode_utf16().count();
        if let Some(tag) = tag
            && *position > start
        {
            out.push(Highlight {
                start,
                end: *position,
                tag: tag.into(),
            });
        }
        return;
    }
    for child in node.children() {
        walk(&child, tag, position, out);
    }
}

/// The prose of a text, for spell checking: UTF-16 ranges of its markup's words, in order.
///
/// Plain text and the quotes inside it (an apostrophe is a smart quote in Typst's markup, so
/// that "don't" stays one range), in headings, emphasis and content blocks too; not code,
/// math, raw text, labels, references, links, escapes or comments.
pub fn prose(text: &str) -> Vec<(usize, usize)> {
    let root = parse(text);
    let mut out = Vec::new();
    let mut position = 0;
    walk_prose(&root, false, &mut position, &mut out);
    out
}

fn walk_prose(
    node: &SyntaxNode,
    in_raw: bool,
    position: &mut usize,
    out: &mut Vec<(usize, usize)>,
) {
    if node.children().len() == 0 {
        let start = *position;
        *position += node.leaf_text().encode_utf16().count();
        let wanted = !in_raw && matches!(node.kind(), SyntaxKind::Text | SyntaxKind::SmartQuote);
        if !wanted || *position == start {
            return;
        }
        match out.last_mut() {
            Some(last) if last.1 == start => last.1 = *position,
            _ => out.push((start, *position)),
        }
        return;
    }
    let in_raw = in_raw || node.kind() == SyntaxKind::Raw;
    for child in node.children() {
        walk_prose(child, in_raw, position, out);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn tags_headings_and_comments_in_utf16() {
        let found = highlights("// ü\n= Ä");
        assert_eq!(
            found[0],
            Highlight {
                start: 0,
                end: 4,
                tag: HighlightTag::Comment
            }
        );
        assert!(
            found
                .iter()
                .any(|h| h.tag == HighlightTag::Heading && h.end == 8)
        );
    }

    #[test]
    fn plain_text_has_no_highlights() {
        assert!(highlights("just words").is_empty());
        assert!(highlights("").is_empty());
    }

    #[test]
    fn prose_is_the_markup_words_only() {
        let text = "= Tïtle\n\nWe don't `raw wrd` $x y$ #f(a)[in blok] <lbl> @ref // cmt\n";
        let words: Vec<String> = prose(text)
            .iter()
            .map(|&(a, b)| {
                String::from_utf16(&text.encode_utf16().collect::<Vec<_>>()[a..b]).unwrap()
            })
            .collect();
        assert!(words.iter().any(|w| w.contains("Tïtle")), "{words:?}");
        assert!(words.iter().any(|w| w.contains("don't")), "{words:?}");
        assert!(words.iter().any(|w| w.contains("in blok")), "{words:?}");
        for left_out in ["wrd", "x", "lbl", "ref", "cmt", "f"] {
            assert!(
                words.iter().all(|w| !w.split(' ').any(|p| p == left_out)),
                "{left_out}: {words:?}"
            );
        }
    }

    #[test]
    fn no_prose_in_code_alone() {
        assert!(prose("#let x = 1").is_empty());
        assert!(prose("").is_empty());
    }
}
