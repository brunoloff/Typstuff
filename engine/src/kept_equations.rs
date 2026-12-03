//! An equation being typed often does not compile until it is finished (a name half typed, a
//! bracket not closed yet). Shown as code, it would flash red at each letter; instead the pages
//! show it as it last compiled. What each compile showed of each file is remembered, and an
//! equation with an error is found in it again: the same equation, the typing since inside it.

use std::collections::HashMap;
use std::ops::Range;

use typst::syntax::{FileId, LinkedNode, Side, Source, SyntaxKind};

/// A stretch of a file shown in place of its real text: as code, or as the equation it was.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Stretch {
    pub range: Range<usize>,
    /// The equation's text as it last compiled, shown in its place (instead of as code).
    pub earlier: Option<String>,
}

impl Stretch {
    pub fn as_code(range: Range<usize>) -> Self {
        Self {
            range,
            earlier: None,
        }
    }
}

/// What the last compile shown showed of a file: its real text, and its stretches not shown
/// as they are.
#[derive(Debug, Clone)]
struct Shown {
    text: Source,
    stretches: Vec<Stretch>,
}

/// What the last compile shown showed of each file.
#[derive(Debug, Default)]
pub struct KeptEquations {
    files: HashMap<FileId, Shown>,
}

impl KeptEquations {
    /// Remembers what a compile showed of a file (stretches empty: all of it as it is).
    pub fn remember(&mut self, text: Source, stretches: Vec<Stretch>) {
        self.files.insert(text.id(), Shown { text, stretches });
    }

    /// For an equation of `text` (at `range`, bytes) that has an error: the text it was when
    /// last shown, if it was shown then (not as code) and only its inside changed since.
    pub fn earlier(&self, id: FileId, text: &str, range: &Range<usize>) -> Option<String> {
        if !is_equation(text, range) {
            return None;
        }
        let shown = self.files.get(&id)?;
        let old = shown.text.text();
        let (same_before, same_after) = unchanged_ends(old, text);
        if range.start > same_before || text.len() - range.end > same_after {
            return None; // the change reaches outside the equation
        }
        let then = range.start..old.len() - (text.len() - range.end);
        if let Some(kept) = shown.stretches.iter().find(|s| s.range == then) {
            return kept.earlier.clone(); // still being typed: as it was before then
        }
        let overlaps = |s: &Stretch| s.range.start < then.end && then.start < s.range.end;
        if shown.stretches.iter().any(overlaps) || !is_equation(old, &then) {
            return None;
        }
        Some(old[then].to_string())
    }
}

/// How many bytes at the start, and at the end, two texts have in common (whole characters,
/// not overlapping in the shorter).
fn unchanged_ends(a: &str, b: &str) -> (usize, usize) {
    let before = a
        .char_indices()
        .zip(b.chars())
        .find(|((_, x), y)| x != y)
        .map_or(a.len().min(b.len()), |((at, _), _)| at);
    let room = a.len().min(b.len()) - before;
    let after = a[before..]
        .chars()
        .rev()
        .zip(b[before..].chars().rev())
        .take_while(|(x, y)| x == y)
        .map(|(x, _)| x.len_utf8())
        .scan(0, |sum, n| {
            *sum += n;
            Some(*sum)
        })
        .take_while(|sum| *sum <= room)
        .last()
        .unwrap_or(0);
    (before, after)
}

/// Whether `range` of `text` is exactly an equation in markup.
fn is_equation(text: &str, range: &Range<usize>) -> bool {
    if range.end > text.len() || range.is_empty() {
        return false;
    }
    let source = Source::detached(text);
    let root = LinkedNode::new(source.root());
    let Some(leaf) = root.leaf_at(range.start, Side::After) else {
        return false;
    };
    leaf.parent().is_some_and(|equation| {
        equation.kind() == SyntaxKind::Equation
            && equation.range() == *range
            && equation
                .parent()
                .is_some_and(|p| p.kind() == SyntaxKind::Markup)
    })
}
