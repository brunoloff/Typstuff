//! The machine PhiTeX builds on: the project's files from memory, under a folder of their own
//! that is nowhere on disk, then TeX Live's through kpathsea (or Shelf's: crate::latex::shelf).

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex, OnceLock, PoisonError, RwLock};

use phitex_kpse::{Format, Kpse};
use phitex_live::dvipdf::DpxFinder;
use phitex_live::host::Host;
use phitex_tex::{Finder, ToolFinder, ToolSearch, XeTeX};

/// Where the project's files seem to be, to the engine.
pub const ROOT: &str = "/typstuff-project";

/// Files typstuff gives every build after the project's own: how it draws its AI requests
/// (`typstuff.sty`, in the project, loads it where it exists).
const BUILTIN: &[(&str, &[u8])] = &[(
    "typstuff-app.sty",
    include_bytes!("builtin/typstuff-app.sty"),
)];

/// The project's files by their project path, as the editor has them.
#[derive(Default)]
pub struct Project {
    files: RwLock<HashMap<String, Arc<Vec<u8>>>>,
}

impl Project {
    pub fn put(&self, path: &str, bytes: Vec<u8>) {
        self.write().insert(path.to_owned(), Arc::new(bytes));
    }

    /// Whether the project has a file at a path (a builtin's name aside).
    pub fn contains(&self, path: &str) -> bool {
        self.files
            .read()
            .unwrap_or_else(PoisonError::into_inner)
            .contains_key(path)
    }

    pub fn remove(&self, path: &str) {
        self.write().remove(path);
    }

    /// A project file's bytes, else a builtin's (BUILTIN).
    pub fn get(&self, path: &str) -> Option<Arc<Vec<u8>>> {
        let found = self
            .files
            .read()
            .unwrap_or_else(PoisonError::into_inner)
            .get(path)
            .cloned();
        found.or_else(|| builtin(path).map(|bytes| Arc::new(bytes.to_vec())))
    }

    fn write(&self) -> std::sync::RwLockWriteGuard<'_, HashMap<String, Arc<Vec<u8>>>> {
        self.files.write().unwrap_or_else(PoisonError::into_inner)
    }

    /// The project file a name TeX asks for is (`chapters/one`, `./refs.bib`), as TeX finds it
    /// from the main file's folder: the name, else the name with `extension`.
    pub fn find(&self, name: &str, extension: &str) -> Option<String> {
        let name = name
            .strip_prefix(ROOT)
            .unwrap_or(name)
            .trim_start_matches('/');
        let name = name.strip_prefix("./").unwrap_or(name);
        let files = self.files.read().unwrap_or_else(PoisonError::into_inner);
        let with = format!("{name}{extension}");
        [name, with.as_str()]
            .into_iter()
            .find(|n| files.contains_key(*n) || builtin(n).is_some())
            .map(str::to_owned)
    }

    /// A file's place to the engine.
    pub fn place(path: &str) -> PathBuf {
        Path::new(ROOT).join(path)
    }

    /// The project path of a place the engine names, if it is the project's.
    pub fn path_of(place: &Path) -> Option<String> {
        let rest = place.strip_prefix(ROOT).ok()?;
        Some(rest.to_string_lossy().into_owned())
    }
}

/// A builtin file's bytes (BUILTIN), by its name.
fn builtin(path: &str) -> Option<&'static [u8]> {
    BUILTIN
        .iter()
        .find(|(name, _)| *name == path)
        .map(|(_, bytes)| *bytes)
}

/// kpathsea for `progname`, its `texmf.cnf` found beside `tex` on `PATH`; none without TeX
/// Live. The current folder is left out of its searches: the project's files are in memory.
pub fn kpse(progname: &str, engine: &str) -> Option<Kpse> {
    let dir = std::env::var_os("PATH").and_then(|p| {
        std::env::split_paths(&p)
            .map(|d| d.join("tex"))
            .filter_map(|t| t.canonicalize().ok())
            .find(|t| t.is_file())
            .and_then(|t| t.parent().map(Path::to_path_buf))
    })?;
    let mut k = Kpse::new(&dir, progname, engine);
    k.var_value("TEXMF")?;
    for format in [Format::Tex, Format::Bib, Format::Bst, Format::Ist] {
        k.drop_cwd(format);
    }
    Some(k)
}

/// kpathsea's format for a font-side file, by its extension.
pub fn font_format(name: &str) -> Format {
    match Path::new(name).extension().and_then(|e| e.to_str()) {
        Some("tfm") => Format::Tfm,
        Some("vf") => Format::Vf,
        Some("map") => Format::FontMap,
        Some("pfb" | "pfa") => Format::Type1,
        Some("enc") => Format::Enc,
        Some("otf") => Format::OpenType,
        Some("ttf" | "ttc") => Format::TrueType,
        _ => Format::Tex,
    }
}

/// TeX Live through kpathsea, after the project's files.
pub struct TexLive {
    pub project: Arc<Project>,
    kpse: Arc<Mutex<Kpse>>,
    /// Its `TEXMF` trees' folders, for Host::distribution.
    trees: Vec<PathBuf>,
    /// Where XeTeX's font index is kept.
    cache: PathBuf,
    xetex: OnceLock<Option<XeTeX>>,
    dpx: OnceLock<Option<Arc<DpxFinder>>>,
}

impl TexLive {
    /// None without TeX Live.
    pub fn new(project: Arc<Project>, progname: &str, engine: &str, cache: &Path) -> Option<Self> {
        let mut kpse = kpse(progname, engine)?;
        let trees = [
            "TEXMFDIST",
            "TEXMFLOCAL",
            "TEXMFSYSVAR",
            "TEXMFVAR",
            "TEXMFHOME",
        ]
        .iter()
        .filter_map(|var| kpse.var_value(var))
        .map(|v| PathBuf::from(String::from_utf8_lossy(&v).replace("!!", "")))
        .collect();
        Some(Self {
            project,
            kpse: Arc::new(Mutex::new(kpse)),
            trees,
            cache: cache.to_path_buf(),
            xetex: OnceLock::new(),
            dpx: OnceLock::new(),
        })
    }

    fn lookup(&self, name: &str, format: Format) -> Option<PathBuf> {
        let mut kpse = self.kpse.lock().unwrap_or_else(PoisonError::into_inner);
        let found = kpse.find_file(name.as_bytes(), format, false)?;
        Some(phitex_kpse::path_of(&found).to_path_buf())
    }

    /// A tool's file (a .bib, a .bst): the project's first.
    fn tool_file(&self, search: ToolSearch, name: &str) -> Option<(String, Vec<u8>)> {
        let (format, extension) = match search {
            ToolSearch::BibData => (Format::Bib, ".bib"),
            ToolSearch::BibStyle => (Format::Bst, ".bst"),
            ToolSearch::IndexStyle => (Format::Ist, ".ist"),
            _ => return None,
        };
        if let Some(path) = self.project.find(name, extension) {
            let place = Project::place(&path);
            return Some((
                place.to_string_lossy().into_owned(),
                self.project.get(&path)?.to_vec(),
            ));
        }
        let place = self.lookup(name, format)?;
        Some((
            place.to_string_lossy().into_owned(),
            std::fs::read(&place).ok()?,
        ))
    }
}

/// A file's stat, as a key that changes when the file does.
pub fn disk_stamp(path: &Path) -> Option<Vec<u8>> {
    let meta = std::fs::metadata(path).ok()?;
    let modified = meta
        .modified()
        .ok()?
        .duration_since(std::time::UNIX_EPOCH)
        .ok()?;
    let mut key = meta.len().to_le_bytes().to_vec();
    key.extend(modified.as_nanos().to_le_bytes());
    Some(key)
}

/// A project file's key: a hash of its bytes.
pub fn project_stamp(bytes: &[u8]) -> Vec<u8> {
    phitex_live::tex::fingerprint(bytes).to_le_bytes().to_vec()
}

impl Host for TexLive {
    fn locate(&self, name: &str) -> Option<PathBuf> {
        match self.project.find(name, ".tex") {
            Some(path) => Some(Project::place(&path)),
            None => self.lookup(name, Format::Tex),
        }
    }

    fn locate_font(&self, name: &str) -> Option<PathBuf> {
        match self.project.find(name, "") {
            Some(path) => Some(Project::place(&path)),
            None => self.lookup(name, font_format(name)),
        }
    }

    fn read(&self, path: &Path) -> Option<Vec<u8>> {
        match Project::path_of(path) {
            Some(project) => self.project.get(&project).map(|b| b.to_vec()),
            None => std::fs::read(path).ok(),
        }
    }

    fn stamp(&self, path: &Path) -> Option<Vec<u8>> {
        match Project::path_of(path) {
            Some(project) => self.project.get(&project).map(|b| project_stamp(&b)),
            None => disk_stamp(path),
        }
    }

    fn distribution(&self, path: &Path) -> bool {
        self.trees.iter().any(|t| path.starts_with(t))
    }

    fn release(&self) -> String {
        format!("TeX Live {:?}", self.trees)
    }

    fn has_format_file(&self, name: &str) -> bool {
        self.lookup(name, Format::Tex).is_some()
    }

    fn format_finder(&self) -> Option<Finder> {
        let kpse = self.kpse.clone();
        Some(Arc::new(move |key: &str| {
            let (name, format) = match phitex_tex::font_name(key) {
                Some(name) => (name, font_format(name)),
                None => (key, Format::Tex),
            };
            let found = kpse
                .lock()
                .unwrap_or_else(PoisonError::into_inner)
                .find_file(name.as_bytes(), format, false)?;
            let path = phitex_kpse::path_of(&found).to_path_buf();
            Some((
                path.to_string_lossy().into_owned(),
                std::fs::read(&path).ok()?,
            ))
        }))
    }

    fn xetex(&self) -> Option<XeTeX> {
        self.xetex
            .get_or_init(|| super::xetex::fonts(&self.cache))
            .clone()
    }

    fn dpx_finder(&self) -> Option<Arc<DpxFinder>> {
        self.dpx
            .get_or_init(|| super::xetex::dpx_finder(self.project.clone()))
            .clone()
    }

    fn tool_finder(&self) -> Option<ToolFinder> {
        let me = Arc::new(Self {
            project: self.project.clone(),
            kpse: self.kpse.clone(),
            trees: self.trees.clone(),
            cache: self.cache.clone(),
            xetex: OnceLock::new(),
            dpx: OnceLock::new(),
        });
        Some(Arc::new(move |search: ToolSearch, name: &str| {
            me.tool_file(search, name)
        }))
    }
}
