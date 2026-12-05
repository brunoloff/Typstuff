//! Where a LaTeX build's pages show the source, from PhiTeX's glyph origins: carets, selections,
//! and the place under a point (a click). The geometry is the shared one
//! (crate::page_geometry); what is LaTeX's own is the boxes (from each glyph's baseline and font
//! size: PhiTeX gives no glyph heights) and the fallbacks where the source shows nothing: a
//! command, an empty line, the space just typed after a word.

use std::ops::Range;
use std::sync::Arc;

use phitex_tex::PageOrigins;

use super::compiled::{Caret, Compiled};
use crate::latex_syntax::utf16::Utf16;
use crate::page_geometry::{Area, Rect, column, lines, nearest, shape};

/// How far a line's text reaches above its baseline and below it, in its font's size.
const ASCENT: f64 = 0.78;
const DESCENT: f64 = 0.22;
/// A space's width, in its font's size (Computer Modern's interword space).
const SPACE: f64 = 0.333;

/// A glyph of a page: its box, its file (an index into the page's files), the bytes it shows,
/// and whether a macro made it (its bytes are then the macro call's).
#[derive(Debug, Clone)]
struct Glyph {
    rect: Rect,
    file: u32,
    bytes: Range<u32>,
    synth: bool,
    size: f64,
}

fn glyphs(origins: &PageOrigins) -> Vec<Glyph> {
    (0..origins.len())
        .filter(|&i| origins.file[i] != u32::MAX && origins.size[i] > 0.0)
        .map(|i| {
            let (x, y, size) = (
                f64::from(origins.x[i]),
                f64::from(origins.y[i]),
                f64::from(origins.size[i]),
            );
            Glyph {
                rect: Rect {
                    left: x,
                    right: x + f64::from(origins.w[i]),
                    top: y - ASCENT * size,
                    bottom: y + DESCENT * size,
                },
                file: origins.file[i],
                bytes: origins.start[i]..origins.end[i],
                synth: origins.is_synth(i),
                size,
            }
        })
        .collect()
}

/// What of a selection a page shows: its selected glyphs' boxes, all its glyphs' boxes, and the
/// bytes selected there.
struct Shown {
    page: usize,
    selected: Vec<Rect>,
    all: Vec<Rect>,
    bytes: Range<u32>,
}

/// A place in a project file a point on the pages shows (UTF-16): exact when the point is on its
/// glyph, aside when a macro made the glyph (a running head, a number, a label's text).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Place {
    pub path: String,
    pub position: usize,
    pub exact: bool,
    pub aside: bool,
}

impl Compiled {
    /// Where a UTF-16 position of a project file shows: once on each page that shows it.
    pub fn carets(&self, path: &str, position: usize) -> Vec<Caret> {
        let Some((text, utf16)) = self.text_of(path) else {
            return Vec::new();
        };
        let byte = utf16.byte(position);
        self.pages_showing(path, byte)
            .into_iter()
            .filter_map(|page| {
                let (files, origins) = self.page_origins(page)?;
                let file = self.file_index(&files, path)?;
                let mine: Vec<Glyph> = glyphs(&origins)
                    .into_iter()
                    .filter(|g| g.file == file)
                    .collect();
                caret_on(&mine, &text, byte).map(|(x, top, height, exact)| Caret {
                    page,
                    x,
                    top,
                    height,
                    exact,
                })
            })
            .collect()
    }

    /// The areas a selection of a project file's UTF-16 range covers, as an editor draws it.
    pub fn selection(&self, path: &str, from: usize, to: usize) -> Vec<Area> {
        let Some((_, utf16)) = self.text_of(path) else {
            return Vec::new();
        };
        let range = utf16.byte(from)..utf16.byte(to);
        if range.is_empty() {
            return Vec::new();
        }
        let first = self.pages_showing(path, range.start).into_iter().min();
        let last = self.pages_showing(path, range.end).into_iter().max();
        let pages: Vec<usize> = match (first, last) {
            (Some(a), Some(b)) if a <= b => (a..=b).collect(),
            _ => (0..self.pages.len()).collect(),
        };
        let shown: Vec<Shown> = pages
            .into_iter()
            .filter_map(|page| self.selected_on(page, path, &range))
            .collect();
        let (Some(start), Some(end)) = (
            shown.iter().map(|s| s.bytes.start).min(),
            shown.iter().map(|s| s.bytes.end).max(),
        ) else {
            return Vec::new();
        };
        shown
            .iter()
            .flat_map(|s| {
                let lines = lines(s.selected.clone());
                let Some(column) = column(&s.all, &lines) else {
                    return Vec::new();
                };
                shape(
                    s.page,
                    &lines,
                    column,
                    s.bytes.start > start,
                    s.bytes.end < end,
                )
            })
            .collect()
    }

    /// What of a selection a page shows.
    fn selected_on(&self, page: usize, path: &str, range: &Range<usize>) -> Option<Shown> {
        let (files, origins) = self.page_origins(page)?;
        let file = self.file_index(&files, path)?;
        let all = glyphs(&origins);
        let range = u32::try_from(range.start).ok()?..u32::try_from(range.end).ok()?;
        let chosen: Vec<&Glyph> = all
            .iter()
            .filter(|g| g.file == file && selected(g, &range))
            .collect();
        let bytes = chosen.iter().map(|g| g.bytes.start).min()?
            ..chosen.iter().map(|g| g.bytes.end).max()?;
        Some(Shown {
            page,
            selected: chosen.iter().map(|g| g.rect).collect(),
            all: all.iter().map(|g| g.rect).collect(),
            bytes,
        })
    }

    /// The source place nearest a point on a page, in points: before or after the glyph there,
    /// whichever side is nearer. None where the page shows no project text.
    pub fn place_at(&self, page: usize, x: f64, y: f64) -> Option<Place> {
        let (files, origins) = self.page_origins(page)?;
        let mine: Vec<(Glyph, String)> = glyphs(&origins)
            .into_iter()
            .filter_map(|g| {
                let path = self.project_path(files.get(g.file as usize)?)?;
                Some((g, path))
            })
            .collect();
        let rects: Vec<Rect> = mine.iter().map(|(g, _)| g.rect).collect();
        let (index, exact) = nearest(&rects, x, y)?;
        let (glyph, path) = &mine[index];
        let before = x < (glyph.rect.left + glyph.rect.right) / 2.0;
        let byte = if before {
            glyph.bytes.start
        } else {
            glyph.bytes.end
        };
        let (_, utf16) = self.text_of(path)?;
        Some(Place {
            path: path.clone(),
            position: utf16.at(byte as usize),
            exact,
            aside: glyph.synth,
        })
    }

    /// The pages that show a byte of a file: PhiTeX's, else every page.
    fn pages_showing(&self, path: &str, byte: usize) -> Vec<usize> {
        let found = self
            .origin_name(path)
            .map(|name| {
                self.reads
                    .as_ref()
                    .map(|r| r.pages_of_source(&name, byte))
                    .unwrap_or_default()
            })
            .unwrap_or_default();
        if found.is_empty() {
            (0..self.pages.len()).collect()
        } else {
            found
        }
    }

    fn file_index(&self, files: &[String], path: &str) -> Option<u32> {
        let index = files
            .iter()
            .position(|f| self.project_path(f).as_deref() == Some(path))?;
        u32::try_from(index).ok()
    }

    /// A project file's text as built, and its UTF-16 map (made once).
    fn text_of(&self, path: &str) -> Option<(Arc<str>, Arc<Utf16>)> {
        let text = self.texts.get(path)?;
        let mut maps = self
            .utf16
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner);
        let map = maps
            .entry(path.to_owned())
            .or_insert_with(|| Arc::new(Utf16::new(text)))
            .clone();
        Some((Arc::from(text.as_str()), map))
    }
}

/// Whether a glyph shows selected text: a character starting inside the range, or a macro's
/// output whose call overlaps it.
fn selected(glyph: &Glyph, range: &Range<u32>) -> bool {
    if glyph.synth {
        glyph.bytes.start < range.end && glyph.bytes.end > range.start
    } else {
        range.contains(&glyph.bytes.start)
    }
}

/// Where byte `at` shows among a page's glyphs of its file: (x, top, height, exact).
fn caret_on(mine: &[Glyph], text: &str, at: usize) -> Option<(f64, f64, f64, bool)> {
    let at32 = u32::try_from(at).ok()?;
    let line = |g: &Glyph, x: f64, exact: bool| (x, g.rect.top, g.rect.bottom - g.rect.top, exact);
    let text_glyphs = || mine.iter().filter(|g| !g.synth);
    if let Some(g) = text_glyphs().find(|g| g.bytes.start == at32) {
        return Some(line(g, g.rect.left, true));
    }
    if let Some(g) = text_glyphs().find(|g| g.bytes.start < at32 && at32 < g.bytes.end) {
        let share = f64::from(at32 - g.bytes.start) / f64::from(g.bytes.end - g.bytes.start);
        return Some(line(
            g,
            g.rect.left + share * (g.rect.right - g.rect.left),
            true,
        ));
    }
    if let Some(g) = text_glyphs().find(|g| g.bytes.end == at32) {
        return Some(line(g, g.rect.right, true));
    }
    let before = text_glyphs()
        .filter(|g| g.bytes.end < at32)
        .max_by_key(|g| g.bytes.end);
    // The space just typed after a word: a space on.
    if let Some(g) = before {
        let between = text.get(g.bytes.end as usize..at).unwrap_or("");
        if !between.is_empty() && between.chars().all(|c| c == ' ') {
            return Some(line(g, g.rect.right + SPACE * g.size, true));
        }
    }
    // Code, a command, an empty line: faded, at the text that comes next in its paragraph, else
    // after the text before it.
    let after = mine
        .iter()
        .filter(|g| g.bytes.end > at32)
        .min_by_key(|g| g.bytes.start)
        .filter(|g| before.is_none() || !paragraph_ends(text, at, g.bytes.start as usize));
    after
        .map(|g| line(g, g.rect.left, false))
        .or_else(|| before.map(|g| line(g, g.rect.right, false)))
}

/// Whether a paragraph ends between two bytes of a text: an empty line.
fn paragraph_ends(text: &str, from: usize, to: usize) -> bool {
    let pieces: Vec<&str> = text.get(from..to).unwrap_or("").split('\n').collect();
    // The whole lines between the two: those after the first piece and before the last.
    pieces.len() > 2
        && pieces[1..pieces.len() - 1]
            .iter()
            .any(|l| l.trim().is_empty())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn glyph(bytes: Range<u32>, left: f64, synth: bool) -> Glyph {
        Glyph {
            rect: Rect {
                left,
                right: left + 5.0,
                top: 2.0,
                bottom: 12.0,
            },
            file: 0,
            bytes,
            synth,
            size: 10.0,
        }
    }

    #[test]
    fn carets_at_glyph_edges_and_fallbacks() {
        // "ab \\foo cd": a at 0, b at 1, c at 8, d at 9; \foo shows nothing.
        let text = "ab \\foo cd";
        let mine = [
            glyph(0..1, 0.0, false),
            glyph(1..2, 5.0, false),
            glyph(8..9, 20.0, false),
            glyph(9..10, 25.0, false),
        ];
        assert_eq!(
            caret_on(&mine, text, 1),
            Some((5.0, 2.0, 10.0, true)),
            "before b"
        );
        assert_eq!(
            caret_on(&mine, text, 10),
            Some((30.0, 2.0, 10.0, true)),
            "after d"
        );
        let space = caret_on(&mine, text, 3).unwrap();
        assert!(
            (space.0 - (10.0 + 3.33)).abs() < 0.01 && space.3,
            "a space on: {space:?}"
        );
        assert_eq!(
            caret_on(&mine, text, 5),
            Some((20.0, 2.0, 10.0, false)),
            "in a command: the next text"
        );
        assert_eq!(caret_on(&[], text, 0), None);
    }

    #[test]
    fn a_command_ending_a_paragraph_shows_after_its_text() {
        // "ab \x\n\ncd": \x ends the first paragraph.
        let text = "ab \\x\n\ncd";
        let mine = [
            glyph(0..1, 0.0, false),
            glyph(1..2, 5.0, false),
            glyph(7..8, 0.0, false),
        ];
        assert_eq!(caret_on(&mine, text, 4), Some((10.0, 2.0, 10.0, false)));
        assert!(paragraph_ends(text, 5, 7));
        assert!(!paragraph_ends(text, 2, 5), "within a line");
        assert!(
            !paragraph_ends("a\nb", 0, 3),
            "a line break is no paragraph's end"
        );
    }

    #[test]
    fn a_ligature_is_split_and_a_macros_output_is_not() {
        let fi = [glyph(0..2, 0.0, false)];
        assert_eq!(caret_on(&fi, "fi", 1).unwrap().0, 2.5);
        let latex = glyph(0..6, 0.0, true);
        assert!(selected(&latex, &(2..3)), "a macro's output with its call");
        assert!(!selected(&glyph(4..5, 0.0, false), &(0..4)));
    }
}
