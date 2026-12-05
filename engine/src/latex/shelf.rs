//! LaTeX's files from Shelf (PhiTeX's TeX Live in packs, shelf.phitex.org) when this computer has
//! no TeX Live and downloads are allowed: the release's index, and each pack a build reads
//! fetched once, checked against the release's pack table, and kept in the cache folder
//! (`shelf/<release>/`). The project's own files come first, as with TeX Live.

use std::path::{Path, PathBuf};
use std::sync::Arc;

use phitex_live::host::Host;
use phitex_shelf::{Files, Index, PackSource};
use phitex_tex::{Finder, ToolFinder, ToolSearch};

use super::host::{Project, project_stamp};

/// The release this PhiTeX builds from, and where Shelf serves it (PhiTeX's own CLI's).
pub const RELEASE: &str = "tl2026.9";
const HOSTS: [&str; 2] = [
    "https://v1.shelf.phitex.org/tl2026/",
    "https://shelf-phitex-v1.pages.dev/tl2026/",
];

/// Where a release's files come from: Shelf's hosts, or a test's.
pub trait Fetch: Send + Sync {
    /// A file of the release (`release-tl2026.9.json`, `h/<pack>.pack`), or why not.
    fn get(&self, name: &str) -> Result<Vec<u8>, String>;
}

/// Shelf's hosts over HTTPS, the next one where the first cannot be reached.
pub struct Web;

impl Fetch for Web {
    fn get(&self, name: &str) -> Result<Vec<u8>, String> {
        use typst_kit::downloader::{Downloader, SystemDownloader};
        let downloader = SystemDownloader::new(concat!("typstuff/", env!("CARGO_PKG_VERSION")));
        let mut failed = Vec::new();
        for host in HOSTS {
            let url = format!("{host}{name}");
            match downloader.download(&(), &url) {
                Ok(bytes) => return Ok(bytes),
                Err(error) => failed.push(format!("{url}: {error}")),
            }
        }
        Err(format!(
            "LaTeX's packages could not be downloaded: {}",
            failed.join("; ")
        ))
    }
}

/// A release kept in `dir`: a file read there, else fetched and kept.
struct Kept {
    dir: PathBuf,
    fetch: Arc<dyn Fetch>,
}

impl Kept {
    fn get(&self, name: &str) -> Result<Vec<u8>, String> {
        let place = self.dir.join(name);
        if let Ok(bytes) = std::fs::read(&place) {
            return Ok(bytes);
        }
        let bytes = self.fetch.get(name)?;
        let tmp = place.with_extension("tmp");
        let kept = place
            .parent()
            .map_or(Ok(()), std::fs::create_dir_all)
            .and_then(|()| std::fs::write(&tmp, &bytes))
            .and_then(|()| std::fs::rename(&tmp, &place));
        if let Err(error) = kept {
            eprintln!("typstuff: Shelf's {name} could not be kept: {error}");
        }
        Ok(bytes)
    }

    fn text(&self, name: &str) -> Result<String, String> {
        let gz = self.get(name)?;
        let raw = phitex_shelf::gunzip(&gz).ok_or_else(|| format!("Shelf's {name} is not gzip"))?;
        String::from_utf8(raw).map_err(|_| format!("Shelf's {name} is not UTF-8"))
    }
}

/// The release's index (its rows, search rules and pack table), kept in `dir`.
pub fn index(dir: &Path, fetch: Arc<dyn Fetch>) -> Result<Arc<Index>, String> {
    let kept = Kept {
        dir: dir.to_path_buf(),
        fetch,
    };
    let meta = kept.get(&format!("release-{RELEASE}.json"))?;
    let meta: serde_json::Value =
        serde_json::from_slice(&meta).map_err(|e| format!("Shelf's release file: {e}"))?;
    let schema = meta["schema"].as_u64().unwrap_or(0);
    if !phitex_shelf::SCHEMAS.contains(&schema) {
        return Err(format!(
            "Shelf's {RELEASE} is schema {schema}, which this PhiTeX does not read"
        ));
    }
    let index = meta["index"]
        .as_str()
        .ok_or("Shelf's release names no index")?;
    let table = meta["pack_table"]
        .as_str()
        .ok_or("Shelf's release names no pack table")?;
    let index = Index::new(&kept.text(index)?, &meta).with_pack_table(&kept.text(table)?)?;
    Ok(Arc::new(index))
}

/// The release's packs: kept in `dir/h`, else fetched, checked and kept.
pub struct Packs {
    pub index: Arc<Index>,
    pub dir: PathBuf,
    pub fetch: Arc<dyn Fetch>,
}

impl PackSource for Packs {
    fn pack(&self, id: &str) -> Result<Vec<u8>, String> {
        let place = self.dir.join("h").join(format!("{id}.pack"));
        if let Ok(bytes) = std::fs::read(&place) {
            return Ok(bytes);
        }
        let bytes = self.fetch.get(&format!("h/{id}.pack"))?;
        self.index.check(id, &bytes)?;
        let _ = std::fs::create_dir_all(place.parent().unwrap_or(&self.dir))
            .and_then(|()| std::fs::write(&place, &bytes));
        Ok(bytes)
    }
}

/// The machine with Shelf's files: the project's first, then Shelf's.
pub struct ShelfHost {
    pub project: Arc<Project>,
    pub files: Arc<Files>,
}

impl ShelfHost {
    fn project_file(&self, name: &str, extension: &str) -> Option<(String, Vec<u8>)> {
        let path = self.project.find(name, extension)?;
        let place = Project::place(&path).to_string_lossy().into_owned();
        Some((place, self.project.get(&path)?.to_vec()))
    }
}

/// A finder's key as Shelf looks it up: the font side's in its format, TeX's in `tex`.
fn lookup(key: &str) -> (&str, &'static str) {
    match phitex_tex::font_name(key) {
        Some(name) => (name, phitex_shelf::format_of(name)),
        None => (key, "tex"),
    }
}

impl Host for ShelfHost {
    fn locate(&self, name: &str) -> Option<PathBuf> {
        match self.project.find(name, ".tex") {
            Some(path) => Some(Project::place(&path)),
            None => self
                .files
                .find_in(name, "tex")
                .map(|(p, _)| PathBuf::from(p)),
        }
    }

    fn locate_font(&self, name: &str) -> Option<PathBuf> {
        match self.project.find(name, "") {
            Some(path) => Some(Project::place(&path)),
            None => self.files.locate(name).map(PathBuf::from),
        }
    }

    fn read(&self, path: &Path) -> Option<Vec<u8>> {
        if let Some(file) = Project::path_of(path) {
            return self.project.get(&file).map(|b| b.to_vec());
        }
        self.files.read(&path.to_string_lossy()).map(|b| b.to_vec())
    }

    /// A pack's file by its content sum in the index (nothing fetched), the project's by a hash.
    fn stamp(&self, path: &Path) -> Option<Vec<u8>> {
        if let Some(file) = Project::path_of(path) {
            return self.project.get(&file).map(|b| project_stamp(&b));
        }
        let text = path.to_string_lossy();
        let rel = text.strip_prefix(phitex_shelf::TL)?;
        let index = self.files.index();
        let key = index.sum_of(rel).or_else(|| index.pack_of(rel))?;
        Some([b"shelf:".as_slice(), key.as_bytes()].concat())
    }

    fn release(&self) -> String {
        format!("Shelf {}", self.files.index().release())
    }

    fn distribution(&self, path: &Path) -> bool {
        path.to_string_lossy().starts_with(phitex_shelf::TL)
    }

    fn has_format_file(&self, name: &str) -> bool {
        self.files.path_of(name).is_some()
    }

    fn format_finder(&self) -> Option<Finder> {
        let files = self.files.clone();
        Some(Arc::new(move |key: &str| {
            let (name, format) = lookup(key);
            files.find_in(name, format).map(|(p, b)| (p, b.to_vec()))
        }))
    }

    fn content_key(&self) -> Option<phitex_tex::ContentKey> {
        let files = self.files.clone();
        Some(Arc::new(move |key: &str| {
            let (name, format) = lookup(key);
            files.key_in(name, format)
        }))
    }

    fn published_format(&self, name: &str) -> Option<Vec<u8>> {
        self.files.published_format(name)
    }

    fn publishes_format(&self, name: &str) -> bool {
        self.files.publishes_format(name)
    }

    fn tool_finder(&self) -> Option<ToolFinder> {
        let me = Arc::new(Self {
            project: self.project.clone(),
            files: self.files.clone(),
        });
        Some(Arc::new(move |search: ToolSearch, name: &str| {
            let extension = match search {
                ToolSearch::BibStyle => ".bst",
                ToolSearch::BibData => ".bib",
                ToolSearch::IndexStyle => ".ist",
                _ => return None,
            };
            let named = if name.ends_with(extension) {
                name.to_owned()
            } else {
                format!("{name}{extension}")
            };
            me.project_file(name, extension)
                .or_else(|| me.files.find(&named).map(|(p, b)| (p, b.to_vec())))
        }))
    }
}

#[cfg(test)]
mod tests {
    use std::collections::HashMap;
    use std::sync::Mutex;

    use super::*;

    /// A release served from memory, counting what it is asked.
    struct Served(HashMap<String, Vec<u8>>, Mutex<Vec<String>>);

    impl Fetch for Served {
        fn get(&self, name: &str) -> Result<Vec<u8>, String> {
            self.1.lock().unwrap().push(name.to_owned());
            self.0
                .get(name)
                .cloned()
                .ok_or_else(|| format!("{name}: not served"))
        }
    }

    fn host(dir: &Path, served: Arc<Served>, index: Index) -> ShelfHost {
        let index = Arc::new(index);
        let packs = Arc::new(Packs {
            index: index.clone(),
            dir: dir.to_path_buf(),
            fetch: served,
        });
        let project = Arc::new(Project::default());
        project.put("refs.bib", b"@book{a,}".to_vec());
        ShelfHost {
            project,
            files: Arc::new(Files::new(index, packs, phitex_shelf::engine("pdftex"))),
        }
    }

    #[test]
    fn files_come_from_packs_fetched_once_and_kept() {
        let (index, packs) = phitex_shelf::release(
            "test",
            &[(
                "base",
                &[
                    ("tex/latex/base/article.cls", b"% article"),
                    ("bibtex/bib/x/refs.bib", b"@x"),
                ],
            )],
            &[],
        );
        let served = Arc::new(Served(
            packs
                .into_iter()
                .map(|(id, b)| (format!("h/{id}.pack"), b))
                .collect(),
            Mutex::default(),
        ));
        let dir = std::env::temp_dir().join(format!("typstuff-shelf-{}", std::process::id()));
        let shelf = host(&dir, served.clone(), index);
        let found = shelf.locate("article.cls").expect("found in Shelf's index");
        assert_eq!(shelf.read(&found).as_deref(), Some(&b"% article"[..]));
        assert!(
            shelf.stamp(&found).is_some(),
            "keyed by its sum, nothing fetched"
        );
        assert_eq!(served.1.lock().unwrap().len(), 1, "the pack fetched once");
        let tools = shelf.tool_finder().unwrap();
        let (place, bytes) = tools(ToolSearch::BibData, "refs").expect("the project's .bib first");
        assert!(place.starts_with(super::super::host::ROOT) && bytes == b"@book{a,}");
        assert!(
            shelf.locate("missing.sty").is_none(),
            "a name the index lacks: nothing fetched"
        );
        assert_eq!(served.1.lock().unwrap().len(), 1);
        assert!(
            dir.join("h").read_dir().unwrap().count() == 1,
            "the pack kept"
        );
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn a_pack_that_does_not_match_its_table_is_refused() {
        let (index, packs) =
            phitex_shelf::release("test", &[("base", &[("tex/a.sty", b"a")])], &[]);
        let id = packs.keys().next().unwrap().clone();
        let served = Arc::new(Served(
            HashMap::from([(format!("h/{id}.pack"), b"tampered".to_vec())]),
            Mutex::default(),
        ));
        let dir = std::env::temp_dir().join(format!("typstuff-shelf-bad-{}", std::process::id()));
        let packs = Packs {
            index: Arc::new(index),
            dir: dir.clone(),
            fetch: served,
        };
        assert!(packs.pack(&id).is_err());
        assert!(!dir.join("h").exists(), "nothing kept");
    }
}
