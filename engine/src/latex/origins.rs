//! The pages' glyph origins across builds, as PhiTeX's viewer keeps them: a build gives anew the
//! pages it made again, and the edits since the last build (`(file, at, delta)`); a page it did
//! not make again keeps its last origins, their places shifted by the edits.

use std::sync::Arc;

use phitex_live::session::Session;
use phitex_tex::PageOrigins;

use super::compiled::PageGlyphs;

/// The last build's pages' origins.
#[derive(Default)]
pub struct KeptOrigins {
    pages: Vec<Option<Arc<PageOrigins>>>,
}

impl KeptOrigins {
    /// The session's origins after a build: the pages made again, and the others kept, shifted.
    pub fn update(&mut self, session: &Session) -> Vec<Option<PageGlyphs>> {
        let Some((now, changed)) = session.origins_update() else {
            self.pages.clear();
            return Vec::new();
        };
        let pages: Vec<Option<Arc<PageOrigins>>> = now
            .pages
            .iter()
            .enumerate()
            .map(|(k, page)| {
                let kept = || self.pages.get(k).cloned().flatten();
                page.clone()
                    .or_else(|| kept().map(|old| Arc::new(shifted(&old, &changed.edits))))
            })
            .collect();
        self.pages.clone_from(&pages);
        pages
            .into_iter()
            .map(|p| p.map(|o| (now.files.clone(), o)))
            .collect()
    }
}

/// A page's origins with their places moved by edits, in order: a byte at or past `at` of its
/// file is `delta` further.
pub fn shifted(old: &PageOrigins, edits: &[(u32, u32, i64)]) -> PageOrigins {
    let mut page = old.clone();
    for &(file, at, delta) in edits {
        for i in 0..page.len() {
            if page.file[i] != file {
                continue;
            }
            for place in [&mut page.start[i], &mut page.end[i]] {
                if *place >= at {
                    *place = u32::try_from((i64::from(*place) + delta).max(0)).unwrap_or(u32::MAX);
                }
            }
        }
    }
    page
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn places_after_an_edit_move() {
        let old = PageOrigins {
            file: vec![0, 0, 1],
            start: vec![5, 20, 20],
            end: vec![6, 21, 21],
            ..PageOrigins::default()
        };
        let page = shifted(&old, &[(0, 10, 3), (0, 22, -1)]);
        assert_eq!(
            page.start,
            [5, 22, 20],
            "before the edit, after it, another file"
        );
        assert_eq!(page.end, [6, 23, 21]);
    }
}
