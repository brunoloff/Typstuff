//! A LaTeX build as the editor reads it: the PDF, its pages' sizes and hashes, the diagnostics
//! at their places in UTF-16, and its pages drawn.

use std::collections::{HashMap, HashSet};
use std::path::Path;
use std::sync::{Arc, Mutex, PoisonError};

use hayro::hayro_syntax::Pdf;
use phitex_live::session::Reads;
use phitex_render::Renderer;
use phitex_tex::Severity;

use super::host::Project;
use crate::render::Image;

/// A diagnostic at a place in a project file (UTF-16; none when `path` is empty: a package's).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Diagnostic {
    pub error: bool,
    pub message: String,
    pub hints: String,
    pub path: String,
    pub start: usize,
    pub end: usize,
}

/// A page: its size in points and a hash of what it shows.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Page {
    pub width: f64,
    pub height: f64,
    pub hash: u64,
}

/// Where a place of a file shows on a page: the glyph there (else the next one), its left and
/// its line's top and height, in points; exact when a glyph of the place itself.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Caret {
    pub page: usize,
    pub x: f64,
    pub top: f64,
    pub height: f64,
    pub exact: bool,
}

/// One build's outcome.
pub struct Compiled {
    pub pdf: Arc<[u8]>,
    pub pages: Vec<Page>,
    pub diagnostics: Vec<Diagnostic>,
    /// The warnings at their places come later (crate::latex::world::LatexWorld::warnings).
    pub warnings_pending: bool,
    /// The project files the build read.
    pub uses: HashSet<String>,
    /// The project's texts as built.
    pub texts: Arc<HashMap<String, String>>,
    /// The pages' glyph origins, as the build had them.
    reads: Option<Reads>,
    /// Each page's glyph origins, taken of the live session after the build (a page the build
    /// did not make again has its glyphs there only).
    origins: Vec<Option<PageGlyphs>>,
    renderer: Mutex<Renderer>,
}

/// A page's glyph origins and the files they name.
pub type PageGlyphs = (Vec<String>, Arc<phitex_tex::PageOrigins>);

impl Compiled {
    pub fn new(
        pdf: Arc<[u8]>,
        hashes: &[u64],
        diagnostics: Vec<Diagnostic>,
        uses: HashSet<String>,
        texts: Arc<HashMap<String, String>>,
        reads: Option<Reads>,
        origins: Vec<Option<PageGlyphs>>,
    ) -> Self {
        let pages = page_sizes(&pdf)
            .into_iter()
            .enumerate()
            .map(|(i, (width, height))| Page {
                width,
                height,
                hash: hashes.get(i).copied().unwrap_or(i as u64),
            })
            .collect();
        Self {
            pdf,
            pages,
            diagnostics,
            warnings_pending: false,
            uses,
            texts,
            reads,
            origins,
            renderer: Mutex::default(),
        }
    }

    /// Page `page` drawn at `scale` pixels per point, on white; none for no such page.
    pub fn render(&self, page: usize, scale: f32) -> Option<Image> {
        let size = self.pages.get(page)?;
        if !scale.is_finite() || scale <= 0.0 {
            return None;
        }
        let mut renderer = self.renderer.lock().unwrap_or_else(PoisonError::into_inner);
        let strip = renderer.draw_part(
            &self.pdf,
            page,
            [0.0, 0.0, size.width, size.height],
            f64::from(scale),
        )?;
        Some(Image {
            width: strip.w,
            height: strip.h,
            data: strip.rgba,
        })
    }
}

impl Compiled {
    /// Where a UTF-16 position of a project file shows: on the first page that shows it.
    pub fn caret(&self, path: &str, position: usize) -> Option<Caret> {
        let reads = self.reads.as_ref()?;
        let byte = byte_of(self.texts.get(path)?, position);
        let (files, _) = self.page_origins(0)?;
        let name = files
            .iter()
            .find(|f| origin_path(f, &self.texts).as_deref() == Some(path))?;
        let at = u32::try_from(byte).ok()?;
        reads
            .pages_of_source(name, byte)
            .into_iter()
            .find_map(|page| {
                let (files, origins) = self.page_origins(page)?;
                let file = u32::try_from(files.iter().position(|f| f == name)?).ok()?;
                let (x, top, height, exact) = glyph_caret(&origins, file, at)?;
                Some(Caret {
                    page,
                    x,
                    top,
                    height,
                    exact,
                })
            })
    }

    /// A page's glyph origins and the files they name, as the build left them.
    fn page_origins(&self, page: usize) -> Option<PageGlyphs> {
        self.origins.get(page).cloned().flatten()
    }
}

/// The glyph of `file` at `at` (bytes) on a page, else the first after it: its left, its line's
/// top and height (from its font size), whether it is the place's own.
fn glyph_caret(
    origins: &phitex_tex::PageOrigins,
    file: u32,
    at: u32,
) -> Option<(f64, f64, f64, bool)> {
    let mut after: Option<usize> = None;
    for i in 0..origins.len() {
        if origins.file[i] != file || origins.is_synth(i) {
            continue;
        }
        if origins.start[i] <= at && at < origins.end[i] {
            return Some(place(origins, i, true));
        }
        if origins.start[i] >= at && after.is_none_or(|a| origins.start[i] < origins.start[a]) {
            after = Some(i);
        }
    }
    after.map(|i| place(origins, i, false))
}

fn place(origins: &phitex_tex::PageOrigins, i: usize, exact: bool) -> (f64, f64, f64, bool) {
    let size = f64::from(origins.size[i]);
    (
        f64::from(origins.x[i]),
        f64::from(origins.y[i]) - 0.8 * size,
        size,
        exact,
    )
}

/// The byte of a UTF-16 position.
fn byte_of(text: &str, position: usize) -> usize {
    let mut units = 0;
    for (byte, c) in text.char_indices() {
        if units >= position {
            return byte;
        }
        units += c.len_utf16();
    }
    text.len()
}

/// The project path of a file as the engine names it (its place, or its name).
fn origin_path(name: &str, texts: &HashMap<String, String>) -> Option<String> {
    Project::path_of(Path::new(name))
        .or_else(|| texts.contains_key(name).then(|| name.to_owned()))
        .or_else(|| {
            name.strip_prefix("./")
                .filter(|n| texts.contains_key(*n))
                .map(str::to_owned)
        })
}

/// Each page's size in points, as drawn (rotation applied).
fn page_sizes(pdf: &Arc<[u8]>) -> Vec<(f64, f64)> {
    let Ok(read) = Pdf::new(Arc::new(PdfBytes(pdf.clone()))) else {
        return Vec::new();
    };
    read.pages()
        .iter()
        .map(|page| {
            let (w, h) = page.render_dimensions();
            (f64::from(w), f64::from(h))
        })
        .collect()
}

struct PdfBytes(Arc<[u8]>);

impl AsRef<[u8]> for PdfBytes {
    fn as_ref(&self) -> &[u8] {
        &self.0
    }
}

/// PhiTeX's diagnostic as the editor's: its file a project path (none for a package's), its
/// byte range in UTF-16 of the file's text, TeX's help and context as hints. The engine's own
/// checks (not TeX's) are left out.
pub fn diagnostic(
    d: &phitex_tex::Diagnostic,
    main: &str,
    texts: &HashMap<String, String>,
) -> Option<Diagnostic> {
    if d.severity == Severity::Diagnostic {
        return None;
    }
    let path = Project::path_of(Path::new(&d.file))
        .or_else(|| texts.contains_key(&d.file).then(|| d.file.clone()))
        .or_else(|| {
            (Path::new(&d.file).file_name() == Path::new(main).file_name()).then(|| main.to_owned())
        })
        .unwrap_or_default();
    let (start, end) = texts.get(&path).map_or((0, 0), |text| {
        let units = |byte: usize| {
            text.get(..byte.min(text.len()))
                .map_or(0, |s| s.encode_utf16().count())
        };
        (units(d.range.0), units(d.range.1.max(d.range.0)))
    });
    let hints = [d.help.clone().unwrap_or_default(), d.context.clone()]
        .into_iter()
        .filter(|h| !h.trim().is_empty())
        .collect::<Vec<_>>()
        .join("\n");
    Some(Diagnostic {
        error: d.severity == Severity::Error,
        message: d.message.clone(),
        hints,
        path,
        start,
        end,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tex(file: &str, range: (usize, usize), severity: Severity) -> phitex_tex::Diagnostic {
        phitex_tex::Diagnostic {
            file: file.to_owned(),
            range,
            line: 1,
            severity,
            message: "Undefined control sequence".to_owned(),
            context: "l.1 \\nope".to_owned(),
            help: Some("The control sequence is not defined.".to_owned()),
        }
    }

    #[test]
    fn diagnostics_are_placed_in_utf16_of_project_files() {
        let texts = HashMap::from([("main.tex".to_owned(), "ü \\nope".to_owned())]);
        let d = diagnostic(
            &tex("/typstuff-project/main.tex", (3, 8), Severity::Error),
            "main.tex",
            &texts,
        )
        .unwrap();
        assert_eq!(
            (d.path.as_str(), d.start, d.end, d.error),
            ("main.tex", 2, 7, true)
        );
        assert!(d.hints.starts_with("The control sequence") && d.hints.contains("l.1"));
        let by_name = diagnostic(
            &tex("main.tex", (0, 1), Severity::Warning),
            "main.tex",
            &texts,
        )
        .unwrap();
        assert_eq!((by_name.path.as_str(), by_name.error), ("main.tex", false));
        let package = diagnostic(
            &tex("/usr/share/texmf/x.sty", (5, 9), Severity::Error),
            "main.tex",
            &texts,
        )
        .unwrap();
        assert_eq!((package.path.as_str(), package.start), ("", 0));
        assert!(
            diagnostic(
                &tex("main.tex", (0, 1), Severity::Diagnostic),
                "main.tex",
                &texts
            )
            .is_none()
        );
    }
}
