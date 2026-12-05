//! A click on text that a string value put on the page through code, as a template's
//! `[#title]` showing the `title: "…"` it was called with. Typst gives such glyphs the place of
//! the code showing them, which would put the cursor in the template; the string written in
//! the sources is the place meant, when exactly one string literal holds the text clicked.

use typst::syntax::{FileId, LinkedNode, SyntaxKind};

use crate::glyphs::{GlyphBox, Sources};

/// The file and byte, in the string literal it came from, before or after the glyph at `index`
/// of `found` (a page's glyphs in layout order); None unless one literal holds its text.
pub fn literal_hit(
    found: &[GlyphBox],
    index: usize,
    before: bool,
    sources: &Sources,
) -> Option<(FileId, usize)> {
    let glyph = found.get(index)?;
    let shown = glyph.shown.as_ref()?;
    let (first, piece) = run(found, index)?;
    let mut places = literals(sources)
        .filter(|&(_, _, content)| content.get(first..first + piece.len()) == Some(piece.as_str()));
    let (file, start, _) = places.next()?;
    if places.next().is_some() {
        return None; // the same text in several strings: which one is not known
    }
    let end = if before { 0 } else { shown.text.len() };
    Some((file, start + shown.offset + end))
}

/// The text shown by the glyphs around `index` from the same code, in order, from the offset
/// of its first character.
fn run(found: &[GlyphBox], index: usize) -> Option<(usize, String)> {
    let glyph = &found[index];
    let same = |g: &&GlyphBox| g.file == glyph.file && g.bytes == glyph.bytes && g.shown.is_some();
    let from = found[..index].iter().rev().take_while(|g| same(g)).count();
    let to = found[index..].iter().take_while(|g| same(g)).count();
    let mut pieces: Vec<_> = found[index - from..index + to]
        .iter()
        .filter_map(|g| g.shown.as_ref())
        .collect();
    pieces.sort_by_key(|s| s.offset);
    let first = pieces.first()?.offset;
    let mut text = String::new();
    for piece in pieces {
        if first + text.len() != piece.offset {
            break; // a gap (a line broken there): the text up to it
        }
        text.push_str(&piece.text);
    }
    (!text.trim().is_empty()).then_some((first, text))
}

/// Every string literal without escapes in the sources: its file, where its content starts
/// and the content.
fn literals<'a>(sources: &'a Sources) -> impl Iterator<Item = (FileId, usize, &'a str)> + 'a {
    sources.all().flat_map(|source| {
        let mut found = Vec::new();
        collect(&LinkedNode::new(source.root()), source.text(), &mut found);
        found
            .into_iter()
            .map(move |(start, end)| (source.id(), start, &source.text()[start..end]))
    })
}

fn collect(node: &LinkedNode, text: &str, out: &mut Vec<(usize, usize)>) {
    let range = node.range();
    if node.kind() == SyntaxKind::Str && range.len() >= 2 {
        let (start, end) = (range.start + 1, range.end - 1);
        if !text[start..end].contains('\\') {
            out.push((start, end));
        }
        return;
    }
    for child in node.children() {
        collect(&child, text, out);
    }
}
