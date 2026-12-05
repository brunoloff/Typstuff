//! The place in the source under a point on a page: where a click puts the cursor and where a
//! selection made on the pages runs to. Unlike Typst's own jump, a point beside the text (in a
//! margin, between lines) gives the nearest text, so that a selection can be dragged anywhere.

use typst::syntax::{FileId, LinkedNode, Source, SyntaxKind};
use typst_layout::PagedDocument;

use crate::glyphs::{GlyphBox, Sources, glyphs};
use crate::string_hit;

/// A byte of a source file.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Hit {
    pub file: FileId,
    pub byte: usize,
    /// Whether the point is on the glyph itself, not only nearest to it.
    pub exact: bool,
    /// Whether the glyph is not the main text: in a page header or footer or an outline's
    /// entry (a copy of text shown elsewhere), or written inside a function or show rule (a
    /// template's "Chapter" label, shown wherever that code runs).
    pub aside: bool,
}

/// The source position nearest to (x, y) on a page, in points from its top left: before or
/// after the glyph there, whichever side is nearer. None when the page shows no source text.
pub fn position_at(
    document: &PagedDocument,
    sources: &mut Sources,
    page: usize,
    x: f64,
    y: f64,
) -> Option<Hit> {
    let content = document.pages().get(page)?;
    let found = glyphs(&content.frame, sources);
    // Nearest line first, then nearest along it.
    let distance = |glyph: &GlyphBox| {
        (
            outside(y, glyph.top, glyph.bottom),
            outside(x, glyph.left, glyph.right),
        )
    };
    let (index, glyph) = found.iter().enumerate().min_by(|(_, a), (_, b)| {
        distance(a)
            .partial_cmp(&distance(b))
            .unwrap_or(std::cmp::Ordering::Equal)
    })?;
    // Beyond a space that ends a line, its far side would be the next line's start.
    let space = sources
        .get(glyph.file)
        .and_then(|source| source.text().get(glyph.bytes.clone()))
        .is_some_and(|text| text.trim().is_empty());
    let before = x < (glyph.left + glyph.right) / 2.0 || (space && x > glyph.right);
    let exact = distance(glyph) == (0.0, 0.0);
    // Text a string value put there through code: the string as written, if it can be found.
    if let Some((file, byte)) = string_hit::literal_hit(&found, index, before, sources) {
        return Some(Hit {
            file,
            byte,
            exact,
            aside: false,
        });
    }
    let aside = glyph.aside
        || sources
            .get(glyph.file)
            .is_some_and(|source| in_template(source, glyph.bytes.start));
    Some(Hit {
        file: glyph.file,
        byte: if before {
            glyph.bytes.start
        } else {
            glyph.bytes.end
        },
        exact,
        aside,
    })
}

/// Whether a byte of a source is inside a closure or a show rule's transformation.
fn in_template(source: &Source, byte: usize) -> bool {
    let root = LinkedNode::new(source.root());
    let Some(leaf) = root.leaf_at(byte + 1, typst::syntax::Side::Before) else {
        return false;
    };
    let mut node = Some(leaf);
    while let Some(here) = node {
        if matches!(here.kind(), SyntaxKind::Closure | SyntaxKind::ShowRule) {
            return true;
        }
        node = here.parent().cloned();
    }
    false
}

/// How far a coordinate is outside [low, high]; 0 inside.
fn outside(value: f64, low: f64, high: f64) -> f64 {
    (low - value).max(value - high).max(0.0)
}
