//! Showing a document that does not compile: its errors' text is set as marked code, so that
//! the rest compiles and lays out as it is. The project's text is never changed; a copy of each
//! file with errors gets text inserted around them, and a backslash before each punctuation
//! character in them (which makes it a plain character: nothing in an error is markup or code
//! any more), and the compile of that copy is what the pages show. Since text is only
//! inserted, every place of the real text has its place in the copy, and back; and markup text
//! keeps its characters' places on the pages (a string handed to a function would not).

use std::ops::Range;

use typst::syntax::{LinkedNode, Side, Source, SyntaxKind};

use crate::kept_equations::Stretch;

/// Before an error's text: a tinted box with its text in it, in a monospace font.
const BEFORE: &str = "#box(fill: rgb(\"#fcebeb\"), stroke: (bottom: 0.8pt + rgb(\"#c93b3b\")), \
                      outset: (y: 1.5pt), inset: (x: 1pt))[#text(font: \"DejaVu Sans Mono\", \
                      size: 0.9em, fill: rgb(\"#a32d2d\"))[";
/// After it; the semicolon ends the embedded code, so that what follows is not taken for more
/// of it (a `[` or `(` right after would be).
const AFTER: &str = "]];";

/// Text inserted into a file: at a byte of the real text, what goes before that byte.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Insertion {
    pub at: usize,
    pub text: String,
}

/// The stretch of the real text to show as code for an error at `range` (bytes): the range
/// itself where it is in markup (or is a markup construct's own token, as an unclosed `$`), else
/// the whole markup-level item it is in (a `#call(…)` with its `#`, an equation).
pub fn stretch_for(source: &Source, range: Range<usize>) -> Range<usize> {
    let text = source.text();
    // A point after a lone `#` ("expected expression"): the `#` is what to show.
    if range.is_empty() && text[..range.start].ends_with('#') {
        return range.start - 1..range.start;
    }
    let root = LinkedNode::new(source.root());
    let Some(leaf) = root.leaf_at(range.start, Side::After) else {
        return range;
    };
    let in_markup = |node: &LinkedNode| {
        node.parent()
            .is_some_and(|p| p.kind() == SyntaxKind::Markup)
    };
    // Markup's own constructs' delimiters (an unclosed `$`, `*`, `_` or backtick): those alone.
    let construct = |node: &LinkedNode| {
        matches!(
            node.kind(),
            SyntaxKind::Equation | SyntaxKind::Strong | SyntaxKind::Emph | SyntaxKind::Raw
        ) && in_markup(node)
    };
    if in_markup(&leaf) || leaf.parent().is_some_and(|parent| construct(parent)) {
        return range;
    }
    let mut node = leaf;
    while !in_markup(&node) {
        let Some(parent) = node.parent() else {
            return range;
        };
        node = parent.clone();
    }
    let item = node.range();
    let start = if text[..item.start].ends_with('#') {
        item.start - 1
    } else {
        item.start
    };
    start.min(range.start)..item.end.max(range.end)
}

/// Before an equation's text shown as it last compiled (that text goes before this): its real
/// text out of sight, in a box of no width on the line, clipped, set on one line and squeezed
/// sideways: a caret in it shows where the equation ends, at the line's height.
const HIDDEN_BEFORE: &str =
    "#box(width: 0pt, height: 0.75em, clip: true)[#scale(x: 1%, origin: left)[#box(width: 100em)[";
/// After it.
const HIDDEN_AFTER: &str = "]]];";

/// The real text with the stretches (bytes, any order, overlapping or not) shown as code, and
/// what was inserted where.
pub fn mark(text: &str, stretches: &[Range<usize>]) -> (String, Vec<Insertion>) {
    let stretches: Vec<Stretch> = stretches.iter().cloned().map(Stretch::as_code).collect();
    mark_stretches(text, &stretches)
}

/// As `mark`, with equations shown as they last compiled where a stretch says so (and is not
/// merged with another).
pub fn mark_stretches(text: &str, stretches: &[Stretch]) -> (String, Vec<Insertion>) {
    let mut insertions = Vec::new();
    for range in merged(text, stretches) {
        let earlier = stretches
            .iter()
            .find(|s| s.range == range)
            .and_then(|s| s.earlier.as_deref());
        insertions.push(Insertion {
            at: range.start,
            text: earlier.map_or(BEFORE.to_string(), |e| format!("{e}{HIDDEN_BEFORE}")),
        });
        for (offset, c) in text[range.clone()].char_indices() {
            if c.is_ascii_punctuation() {
                insertions.push(Insertion {
                    at: range.start + offset,
                    text: "\\".to_string(),
                });
            }
        }
        insertions.push(Insertion {
            at: range.end,
            text: if earlier.is_some() {
                HIDDEN_AFTER
            } else {
                AFTER
            }
            .to_string(),
        });
    }
    let mut out = String::with_capacity(text.len() + insertions.len() * BEFORE.len());
    let mut from = 0;
    for insertion in &insertions {
        out.push_str(&text[from..insertion.at]);
        out.push_str(&insertion.text);
        from = insertion.at;
    }
    out.push_str(&text[from..]);
    (out, insertions)
}

/// The stretches in order, those that overlap or touch merged, each at least a character.
fn merged(text: &str, stretches: &[Stretch]) -> Vec<Range<usize>> {
    let mut sorted: Vec<Range<usize>> = stretches
        .iter()
        .map(|s| s.range.clone())
        .filter(|r| r.start < text.len())
        .collect();
    sorted.sort_by_key(|r| r.start);
    let mut merged: Vec<Range<usize>> = Vec::new();
    for range in sorted {
        let range = range.start..range.end.max(range.start + 1).min(text.len());
        match merged.last_mut() {
            Some(last) if range.start <= last.end => last.end = last.end.max(range.end),
            _ => merged.push(range),
        }
    }
    merged
}

/// A byte of the copy's text in the real text: none inside inserted text.
pub fn real_byte(insertions: &[Insertion], byte: usize) -> Option<usize> {
    let mut shift = 0;
    for insertion in insertions {
        let start = insertion.at + shift;
        if byte < start {
            break;
        }
        if byte < start + insertion.text.len() {
            return None;
        }
        shift += insertion.text.len();
    }
    Some(byte - shift)
}
