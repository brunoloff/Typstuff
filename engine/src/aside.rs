//! Text on the pages that is not the main text: the page headers and footers, page numbers and
//! watermarks, and the outline's entries. Their glyphs point at real text (a running header or
//! an outline entry shows a heading's own words), but the cursor moving down the pages, or a
//! caret for that heading, belongs with the main text.

use typst::foundations::{Content, StyleChain};
use typst::introspection::{Location, Tag};
use typst::model::OutlineEntry;
use typst::pdf::{ArtifactElem, ArtifactKind};

/// The aside elements open at a point of a walk through a page's frames, in layout order.
#[derive(Default)]
pub struct Asides {
    open: Vec<Location>,
}

impl Asides {
    /// Follows a tag of the walk.
    pub fn tag(&mut self, tag: &Tag) {
        match tag {
            Tag::Start(content, _) if is_aside(content) => {
                if let Some(location) = content.location() {
                    self.open.push(location);
                }
            }
            Tag::End(location, _, _) => self.open.retain(|open| open != location),
            Tag::Start(..) => {}
        }
    }

    /// Whether what is laid out now is aside from the main text.
    pub fn active(&self) -> bool {
        !self.open.is_empty()
    }

    /// Forgets what was open, for a new page.
    pub fn clear(&mut self) {
        self.open.clear();
    }
}

fn is_aside(content: &Content) -> bool {
    if content.to_packed::<OutlineEntry>().is_some() {
        return true;
    }
    content.to_packed::<ArtifactElem>().is_some_and(|artifact| {
        matches!(
            artifact.kind.get(StyleChain::default()),
            ArtifactKind::Header
                | ArtifactKind::Footer
                | ArtifactKind::PageNumber
                | ArtifactKind::Watermark
                | ArtifactKind::Background
        )
    })
}
