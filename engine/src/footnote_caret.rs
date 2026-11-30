//! The caret by a footnote's marks, which Typst draws without a place in the source: the marker
//! in the line and the number before the note at the foot of the page. Right after a
//! `#footnote[…]`, the caret stands after the marker in the line (not at the note's text, at the
//! foot of the page, the nearest text in the source); inside an empty `#footnote[]`, after the
//! note's number at the foot of the page, where its text will go.
//!
//! Both marks are found by the element tags around them: the footnote's, with the call's span,
//! around the marker; its entry's, with the same span, around the note.

use typst::foundations::{Element, NativeElement};
use typst::introspection::Tag;
use typst::layout::{Frame, FrameItem, Point, Transform};
use typst::model::{FootnoteElem, FootnoteEntry};
use typst::syntax::{LinkedNode, Side, Source, Span, SyntaxKind};
use typst::text::TextItem;
use typst_layout::PagedDocument;

use crate::caret::Caret;

/// The caret for the cursor by a footnote's marks, if it is right after a footnote call or
/// inside its empty body.
pub fn footnote_carets(document: &PagedDocument, source: &Source, cursor: usize) -> Vec<Caret> {
    let root = LinkedNode::new(source.root());
    for side in [Side::Before, Side::After] {
        let Some(leaf) = root.leaf_at(cursor, side) else {
            continue;
        };
        let Some(call) = footnote_call(&leaf) else {
            continue;
        };
        if call.range().end == cursor {
            return marks(document, call.span(), FootnoteElem::ELEM);
        }
        if empty_body_at(&call, cursor) {
            return marks(document, call.span(), FootnoteEntry::ELEM);
        }
    }
    Vec::new()
}

/// The `footnote(…)[…]` call a leaf is in, if any.
fn footnote_call<'a>(leaf: &LinkedNode<'a>) -> Option<LinkedNode<'a>> {
    let mut node = leaf.parent().cloned();
    while let Some(here) = node {
        if here.kind() == SyntaxKind::FuncCall {
            let callee = here.children().next()?;
            return (callee.kind() == SyntaxKind::Ident && callee.leaf_text() == "footnote")
                .then_some(here);
        }
        node = here.parent().cloned();
    }
    None
}

/// Whether the cursor is between the brackets of the call's empty content body: `[|]`.
fn empty_body_at(call: &LinkedNode, cursor: usize) -> bool {
    let Some(args) = call.children().find(|c| c.kind() == SyntaxKind::Args) else {
        return false;
    };
    args.children().any(|arg| {
        let range = arg.range();
        arg.kind() == SyntaxKind::ContentBlock && range.len() == 2 && range.start + 1 == cursor
    })
}

/// Carets after the glyphs inside each element of a kind with a span: one per place it shows.
fn marks(document: &PagedDocument, span: Span, elem: Element) -> Vec<Caret> {
    let mut found = Vec::new();
    for (page, content) in document.pages().iter().enumerate() {
        let mut walk = Walk {
            span,
            elem,
            depth: 0,
            last: None,
        };
        walk.frame(&content.frame, Transform::identity());
        found.extend(walk.last.map(|(x, top, height)| Caret {
            page,
            x,
            top,
            height,
            exact: true,
        }));
    }
    found
}

/// A walk through a page's frames, keeping the right edge of the last glyph laid out inside the
/// element looked for.
struct Walk {
    span: Span,
    elem: Element,
    depth: usize,
    last: Option<(f64, f64, f64)>,
}

impl Walk {
    fn frame(&mut self, frame: &Frame, transform: Transform) {
        for (pos, item) in frame.items() {
            match item {
                FrameItem::Group(group) => {
                    let inner = transform
                        .pre_concat(Transform::translate(pos.x, pos.y))
                        .pre_concat(group.transform);
                    self.frame(&group.frame, inner);
                }
                FrameItem::Tag(Tag::Start(..)) if self.depth > 0 => self.depth += 1,
                FrameItem::Tag(Tag::Start(content, _))
                    if content.elem() == self.elem && content.span() == self.span =>
                {
                    self.depth = 1;
                }
                FrameItem::Tag(Tag::End(..)) if self.depth > 0 => self.depth -= 1,
                FrameItem::Text(text) if self.depth > 0 => self.text(text, *pos, transform),
                _ => {}
            }
        }
    }

    fn text(&mut self, text: &TextItem, origin: Point, transform: Transform) {
        let metrics = text.font.metrics();
        let end = origin.x + text.width();
        let top = Point::new(end, origin.y - metrics.ascender.at(text.size)).transform(transform);
        let bottom =
            Point::new(end, origin.y - metrics.descender.at(text.size)).transform(transform);
        self.last = Some((
            top.x.to_pt(),
            top.y.min(bottom.y).to_pt(),
            (bottom.y - top.y).abs().to_pt(),
        ));
    }
}
