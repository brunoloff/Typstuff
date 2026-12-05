//! What XeLaTeX needs beyond pdfLaTeX: native fonts, by file through kpathsea and by name through
//! a font index of the system's fonts (fontconfig's list, in its order) and TeX Live's OpenType
//! and TrueType faces; and dvipdfmx's files, to make the XDV a PDF in process.

use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex, OnceLock, PoisonError};

use phitex_kpse::{Format, Kpse};
use phitex_live::dvipdf::{DpxFinder, Format as DpxFormat};
use phitex_otf::index::FaceEntry;
use phitex_tex::{FontIndex, KpseFormat, XeTeX};

use super::host::{Project, kpse};

/// XeTeX's fonts: files by kpathsea as `xetex`, names by the index (made once, then kept in
/// `cache`).
pub fn fonts(cache: &Path) -> Option<XeTeX> {
    let finder = Arc::new(Mutex::new(kpse("xetex", "xetex")?));
    let index = font_index(cache);
    let find = move |name: &str, format: KpseFormat| {
        let format = match format {
            KpseFormat::OpenType => Format::OpenType,
            KpseFormat::TrueType => Format::TrueType,
            KpseFormat::Type1 => Format::Type1,
            KpseFormat::MiscFonts => Format::MiscFonts,
        };
        let found = finder
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .find_file(name.as_bytes(), format, false)?;
        String::from_utf8(found).ok()
    };
    let read = |path: &str| std::fs::read(path).ok().map(Arc::from);
    Some(phitex_live::xefonts::xetex_of(
        Box::new(read),
        Box::new(find),
        index,
    ))
}

/// The font index: kept in `cache` by a hash of the font files it reads (their paths and
/// sizes), made when they change.
fn font_index(cache: &Path) -> Option<FontIndex> {
    static MADE: OnceLock<Option<FontIndex>> = OnceLock::new();
    MADE.get_or_init(|| {
        let faces = font_faces();
        let key = faces
            .iter()
            .fold(phitex_live::tex::Fnv::new(), |h, (path, index, size)| {
                h.add(path.as_os_str().as_encoded_bytes())
                    .add(&index.to_le_bytes())
                    .add(&size.to_le_bytes())
            });
        let kept = cache.join(format!("fonts-{:016x}.pxfi", key.0));
        if let Some(index) = std::fs::read(&kept)
            .ok()
            .and_then(|b| FontIndex::from_bytes(&b))
        {
            return Some(index);
        }
        let index = FontIndex {
            entries: faces.iter().filter_map(|(p, i, _)| face(p, *i)).collect(),
        };
        let _ =
            std::fs::create_dir_all(cache).and_then(|()| std::fs::write(&kept, index.to_bytes()));
        Some(index)
    })
    .clone()
}

fn face(path: &Path, index: u32) -> Option<FaceEntry> {
    let data = std::fs::read(path).ok()?;
    Some(FaceEntry::read(
        &path.to_string_lossy(),
        Arc::from(data),
        index,
    ))
}

/// The faces to index, (file, face index, file size): fontconfig's, in its order, then TeX
/// Live's OpenType and TrueType faces it does not list.
fn font_faces() -> Vec<(PathBuf, u32, u64)> {
    let mut faces: Vec<(PathBuf, u32, u64)> = fc_list();
    let listed: std::collections::HashSet<PathBuf> = faces
        .iter()
        .filter_map(|(p, ..)| p.canonicalize().ok())
        .collect();
    let trees = kpse("xetex", "xetex").and_then(|mut k| k.var_value("TEXMFDIST"));
    for tree in trees
        .iter()
        .map(|t| PathBuf::from(String::from_utf8_lossy(t).into_owned()))
    {
        for kind in ["fonts/opentype", "fonts/truetype"] {
            for file in font_files(&tree.join(kind)) {
                if !file.canonicalize().is_ok_and(|real| listed.contains(&real)) {
                    let size = std::fs::metadata(&file).map_or(0, |m| m.len());
                    faces.extend((0..face_count(&file)).map(|i| (file.clone(), i, size)));
                }
            }
        }
    }
    faces
}

/// fontconfig's fonts, as XeTeX's FcFontList sees them; none without fc-list.
fn fc_list() -> Vec<(PathBuf, u32, u64)> {
    let Ok(out) = std::process::Command::new("fc-list")
        .arg("--format=%{file}\t%{index}\n")
        .output()
    else {
        return Vec::new();
    };
    String::from_utf8_lossy(&out.stdout)
        .lines()
        .filter_map(|line| {
            let (file, index) = line.split_once('\t')?;
            let size = std::fs::metadata(file).map_or(0, |m| m.len());
            Some((PathBuf::from(file), index.parse().ok()?, size))
        })
        .collect()
}

fn font_files(dir: &Path) -> Vec<PathBuf> {
    let mut out = Vec::new();
    let Ok(entries) = std::fs::read_dir(dir) else {
        return out;
    };
    for path in entries.flatten().map(|e| e.path()) {
        if path.is_dir() {
            out.extend(font_files(&path));
        } else if path
            .extension()
            .is_some_and(|e| matches!(e.to_str(), Some("otf" | "ttf" | "ttc")))
        {
            out.push(path);
        }
    }
    out.sort();
    out
}

/// How many faces a font file has: a collection's count, else one.
fn face_count(path: &Path) -> u32 {
    let mut head = [0u8; 12];
    let read =
        std::fs::File::open(path).and_then(|mut f| std::io::Read::read_exact(&mut f, &mut head));
    if read.is_ok() && &head[..4] == b"ttcf" {
        u32::from_be_bytes([head[8], head[9], head[10], head[11]])
    } else {
        1
    }
}

fn dpx_format(format: DpxFormat) -> Format {
    match format {
        DpxFormat::Fontmap => Format::FontMap,
        DpxFormat::Type1 => Format::Type1,
        DpxFormat::TrueType => Format::TrueType,
        DpxFormat::OpenType => Format::OpenType,
        DpxFormat::Cmap => Format::Cmap,
        DpxFormat::Sfd => Format::Sfd,
        DpxFormat::Enc => Format::Enc,
        DpxFormat::Tfm => Format::Tfm,
        DpxFormat::Ofm => Format::Ofm,
        DpxFormat::Vf => Format::Vf,
        DpxFormat::Ovf => Format::Ovf,
        DpxFormat::Pict => Format::Pict,
        DpxFormat::Tex => Format::Tex,
        DpxFormat::ProgramText => Format::ProgramText,
        DpxFormat::ProgramBinary => Format::ProgramText,
        DpxFormat::Pk => Format::Pk,
    }
}

/// dvipdfmx's files: the project's (a picture the document includes) first, then kpathsea's as
/// `dvipdfmx`.
pub fn dpx_finder(project: Arc<Project>) -> Option<Arc<DpxFinder>> {
    let finder = Arc::new(Mutex::new(kpse("dvipdfmx", "pdftex")?));
    let files = project.clone();
    let find = move |name: &[u8], format: DpxFormat, progname: &[u8]| -> Option<Vec<u8>> {
        let text = String::from_utf8_lossy(name);
        if let Some(path) = files.find(&text, "") {
            return Some(
                Project::place(&path)
                    .to_string_lossy()
                    .into_owned()
                    .into_bytes(),
            );
        }
        let mut kpse: std::sync::MutexGuard<'_, Kpse> =
            finder.lock().unwrap_or_else(PoisonError::into_inner);
        kpse.reset_program_name(progname);
        let found = kpse.find_file(name, dpx_format(format), false);
        kpse.reset_program_name(b"dvipdfmx");
        found
    };
    let read = move |path: &[u8]| -> Option<Arc<[u8]>> {
        let place = phitex_kpse::path_of(path);
        match Project::path_of(&place) {
            Some(file) => project.get(&file).map(|b| Arc::from(b.as_slice())),
            None => std::fs::read(&place).ok().map(Arc::from),
        }
    };
    Some(Arc::new(DpxFinder::new(Box::new(find), Box::new(read))))
}
