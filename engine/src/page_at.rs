//! The first page that shows anything of the call a source position is in: text, an image or a
//! shape. For a slide with no text of its own (an image alone), which has no caret to go to,
//! this is the page to show for it, and where its first thing shows the place for a caret.

use std::collections::HashMap;
use std::ops::Range;

use typst::layout::{Abs, Frame, FrameItem, Point, Transform};
use typst::syntax::{LinkedNode, Side, Source, Span, SyntaxKind};
use typst_layout::PagedDocument;

/// Where the first thing a call shows is: its page, and its top left corner and height (at most
/// a line's) in points from the page's top left.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Place {
    pub page: usize,
    pub x: f64,
    pub top: f64,
    pub height: f64,
}

/// The innermost call around byte `cursor` (from a `#` before one, the call).
pub fn call_at(source: &Source, cursor: usize) -> Option<LinkedNode<'_>> {
    let root = LinkedNode::new(source.root());
    let mut node = root.leaf_at(cursor, Side::After)?;
    if node.kind() == SyntaxKind::Hash {
        node = root.leaf_at(node.range().end, Side::After)?;
    }
    while node.kind() != SyntaxKind::FuncCall {
        node = node.parent()?.clone();
    }
    Some(node)
}

/// The first page showing something written in the innermost call around byte `cursor`.
pub fn page_at(document: &PagedDocument, source: &Source, cursor: usize) -> Option<usize> {
    place_at(document, source, cursor).map(|place| place.page)
}

/// Where the first thing written in the innermost call around byte `cursor` shows.
pub fn place_at(document: &PagedDocument, source: &Source, cursor: usize) -> Option<Place> {
    let mut call = Call {
        source,
        range: call_at(source, cursor)?.range(),
        known: HashMap::new(),
    };
    document
        .pages()
        .iter()
        .enumerate()
        .find_map(|(page, content)| {
            let (x, top, height) = call.first_in(&content.frame, Transform::identity())?;
            Some(Place {
                page,
                x,
                top,
                height,
            })
        })
}

/// A call's bytes, and whether each span met so far is inside them.
struct Call<'a> {
    source: &'a Source,
    range: Range<usize>,
    known: HashMap<Span, bool>,
}

impl Call<'_> {
    /// The first item of the call in a frame: its left, top and height.
    fn first_in(&mut self, frame: &Frame, transform: Transform) -> Option<(f64, f64, f64)> {
        for (pos, item) in frame.items() {
            let found = match item {
                FrameItem::Group(group) => {
                    let inner = transform
                        .pre_concat(Transform::translate(pos.x, pos.y))
                        .pre_concat(group.transform);
                    self.first_in(&group.frame, inner)
                }
                FrameItem::Text(text) => {
                    let ours = text.glyphs.iter().any(|g| self.holds(g.span.0));
                    let up = text.font.metrics().ascender.at(text.size);
                    ours.then(|| edge(*pos - Point::with_y(up), text.size, transform))
                }
                FrameItem::Image(_, size, span) => {
                    self.holds(*span).then(|| edge(*pos, size.y, transform))
                }
                FrameItem::Shape(shape, span) => self
                    .holds(*span)
                    .then(|| edge(*pos, shape.bbox(false).size().y, transform)),
                _ => None,
            };
            if found.is_some() {
                return found;
            }
        }
        None
    }

    fn holds(&mut self, span: Span) -> bool {
        if span.id() != Some(self.source.id()) {
            return false;
        }
        let (source, range) = (self.source, &self.range);
        *self.known.entry(span).or_insert_with(|| {
            source.find(span).is_some_and(|node| {
                let r = node.range();
                r.start >= range.start && r.end <= range.end
            })
        })
    }
}

/// A top left corner and a height (at most a line's) on the page.
fn edge(top_left: Point, height: Abs, transform: Transform) -> (f64, f64, f64) {
    let a = top_left.transform(transform);
    let b = (top_left + Point::with_y(height.min(Abs::pt(24.0)))).transform(transform);
    (a.x.to_pt(), a.y.min(b.y).to_pt(), (b.y - a.y).abs().to_pt())
}
