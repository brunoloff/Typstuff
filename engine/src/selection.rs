//! A selection in the source, as the preview draws it on the pages: like a text editor's, not
//! character by character. On each page it runs from where the selection starts to the right
//! edge of the text, covers the whole width of the text down to its last line there, and on
//! that line ends where the selection does.

use std::ops::Range;

use typst::syntax::Source;
use typst_layout::PagedDocument;

use crate::caret::carets_with;
use crate::glyphs::{GlyphBox, Indexes, Sources, glyphs};
use crate::page_geometry::{Column, Line, column, lines, shape};

pub use crate::page_geometry::Area;

/// The areas covering bytes `range` of `source` on the pages: at most three per page.
pub fn selection(document: &PagedDocument, source: &Source, range: Range<usize>) -> Vec<Area> {
    selection_with(document, source, range, None)
}

/// As `selection`, with node indexes kept from earlier calls.
pub fn selection_with(
    document: &PagedDocument,
    source: &Source,
    range: Range<usize>,
    cache: Option<&Indexes>,
) -> Vec<Area> {
    if range.start >= range.end {
        return Vec::new();
    }
    let mut sources = Sources::new([source]).with_cache(cache);
    // Only the pages from the selection's start to its end (all, should either show nowhere).
    let start = carets_with(document, source, range.start, cache)
        .iter()
        .map(|c| c.page)
        .min();
    let end = carets_with(document, source, range.end, cache)
        .iter()
        .map(|c| c.page)
        .max();
    let shown = match (start, end) {
        (Some(start), Some(end)) if start <= end => start..=end,
        _ => 0..=usize::MAX,
    };
    let pages: Vec<(usize, Vec<Line>, Column, Range<usize>)> = document
        .pages()
        .iter()
        .enumerate()
        .filter(|(page, _)| shown.contains(page))
        .filter_map(|(page, content)| {
            let all = glyphs(&content.frame, &mut sources);
            let selected: Vec<GlyphBox> = all
                .iter()
                .filter(|glyph| selected(glyph, &range))
                .cloned()
                .collect();
            let bytes = selected.iter().map(|g| g.bytes.start).min()?
                ..selected.iter().map(|g| g.bytes.end).max()?;
            let lines = lines(selected.iter().map(GlyphBox::rect).collect());
            let rects: Vec<_> = all.iter().map(GlyphBox::rect).collect();
            let column = column(&rects, &lines)?;
            Some((page, lines, column, bytes))
        })
        .collect();
    // The selected text as a whole: what the pages show of it, from its first byte to its last.
    let Some(whole) = pages
        .iter()
        .map(|p| p.3.start)
        .min()
        .zip(pages.iter().map(|p| p.3.end).max())
    else {
        return Vec::new();
    };
    // It goes on from the page before only where this page lacks its start, and on to the next
    // only where it lacks its end: text shown again on several pages (a slide's title on each
    // of its steps) is whole on each, not run together across them.
    pages
        .iter()
        .flat_map(|(page, lines, column, bytes)| {
            shape(
                *page,
                lines,
                *column,
                bytes.start > whole.0,
                bytes.end < whole.1,
            )
        })
        .collect()
}

/// Whether a glyph shows selected text: a character starting inside the range, or a symbol
/// overlapping it.
fn selected(glyph: &GlyphBox, range: &Range<usize>) -> bool {
    if glyph.text {
        range.contains(&glyph.bytes.start)
    } else {
        glyph.bytes.start < range.end && glyph.bytes.end > range.start
    }
}
