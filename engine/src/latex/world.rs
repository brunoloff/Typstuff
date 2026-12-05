//! A project's LaTeX document in PhiTeX: one live session for its main file, given every
//! change of the project's files, building each time it is asked to, as an edit of the last.

use std::collections::{HashMap, HashSet};
use std::path::PathBuf;
use std::sync::Arc;

use phitex_live::host::{Host, Store};
use phitex_live::session::{Job, Session, Status};

use super::compiled::{self, Compiled, Diagnostic};
use super::host::{Project, ROOT, TexLive};
use super::origins::KeptOrigins;
use super::program::program;
use super::shelf;
use super::sink::Outputs;
use super::store::Kept;

/// Where a world keeps what lasts (the formats it makes), and how many threads it builds on.
#[derive(Debug, Clone)]
pub struct Options {
    pub cache: PathBuf,
    pub threads: usize,
    /// Without TeX Live, whether LaTeX's packages may be downloaded from Shelf.
    pub allow_downloads: bool,
    /// The engine of a document that names none (`% !TEX program`): one of program::PROGRAMS.
    pub default_program: &'static str,
}

/// The project's files and its main file's session (made at the first build, made again when
/// the main file or its engine changes).
pub struct LatexWorld {
    options: Options,
    project: Arc<Project>,
    texts: HashMap<String, String>,
    main: Option<String>,
    session: Option<(&'static str, Session)>,
    store: Arc<Kept>,
    origins: KeptOrigins,
}

impl LatexWorld {
    pub fn new(options: Options) -> Self {
        let store = Arc::new(Kept::new(&options.cache));
        Self {
            options,
            project: Arc::default(),
            texts: HashMap::new(),
            main: None,
            session: None,
            store,
            origins: KeptOrigins::default(),
        }
    }

    pub fn set_main(&mut self, path: &str) {
        if self.main.as_deref() != Some(path) {
            self.main = Some(path.to_owned());
            self.session = None;
            self.origins = KeptOrigins::default();
        }
    }

    pub fn set_text(&mut self, path: &str, text: String) {
        let added = !self.project.contains(path);
        self.project.put(path, text.as_bytes().to_vec());
        self.texts.insert(path.to_owned(), text);
        self.changed(path, added);
    }

    /// Replaces the UTF-16 range [start, end) of a text file.
    pub fn edit(&mut self, path: &str, start: usize, end: usize, text: &str) -> Result<(), String> {
        let old = self
            .texts
            .get(path)
            .ok_or_else(|| format!("{path} is not a text of the project"))?;
        let units: Vec<u16> = old.encode_utf16().collect();
        if start > end || end > units.len() {
            return Err(format!("{start}..{end} is outside {path}"));
        }
        let mut new = String::from_utf16(&units[..start]).map_err(|e| e.to_string())?;
        new.push_str(text);
        new.push_str(&String::from_utf16(&units[end..]).map_err(|e| e.to_string())?);
        self.set_text(path, new);
        Ok(())
    }

    /// A file as bytes: one that is UTF-8 is a text all the same (the editor gives the files
    /// it does not edit edit by edit, LaTeX's too, whole), others (pictures) are bytes only.
    pub fn set_bytes(&mut self, path: &str, bytes: Vec<u8>) {
        match String::from_utf8(bytes) {
            Ok(text) => self.set_text(path, text),
            Err(bytes) => {
                let added = !self.project.contains(path);
                self.texts.remove(path);
                self.project.put(path, bytes.into_bytes());
                self.changed(path, added);
            }
        }
    }

    pub fn remove(&mut self, path: &str) {
        self.texts.remove(path);
        self.project.remove(path);
        self.changed(path, false);
    }

    /// Tells the session: the main file's text, another file as changed (read again). A file
    /// new to the project starts the session again: an earlier build may have looked for it in
    /// vain (`\usepackage` of a package written after), which no read recorded.
    fn changed(&mut self, path: &str, added: bool) {
        if added && self.session.is_some() {
            self.session = None;
            self.origins = KeptOrigins::default();
            return;
        }
        let main = self.main.clone();
        let Some((_, session)) = self.session.as_mut() else {
            return;
        };
        if main.as_deref() == Some(path) {
            session.set_text(phitex_live::tex::chars(
                self.texts.get(path).map_or(&[][..], |t| t.as_bytes()),
            ));
        } else {
            session.set_buffer(&Project::place(path).to_string_lossy(), None);
        }
    }

    /// Whether the next build will be slow: the first (the format may be made), or after the
    /// preamble changed (everything is built again).
    pub fn slow_build_ahead(&self) -> bool {
        let Some((_, session)) = &self.session else {
            return true;
        };
        let built = session.built_text().map(|t| preamble(&t).to_owned());
        let now = self
            .main
            .as_ref()
            .and_then(|m| self.texts.get(m))
            .map(|t| preamble(&phitex_live::tex::chars(t.as_bytes())).to_owned());
        built != now
    }

    pub fn compile(&mut self) -> Result<Compiled, String> {
        let main = self.main.clone().ok_or("No main file to compile")?;
        let text = self
            .texts
            .get(&main)
            .cloned()
            .ok_or_else(|| format!("{main} is not a text of the project"))?;
        let engine = program(&text, self.options.default_program)?;
        if self.session.as_ref().is_none_or(|(e, _)| *e != engine) {
            self.session = Some((engine, self.open(&main, &text, engine)?));
            self.origins = KeptOrigins::default();
        }
        let (_, session) = self.session.as_mut().expect("opened above");
        let report = session.build();
        session.wait_streamed();
        let origins = self.origins.update(session);
        let (_, session) = self.session.as_ref().expect("opened above");
        let texts = Arc::new(self.texts.clone());
        let diagnostics: Vec<Diagnostic> = report
            .diagnostics
            .iter()
            .filter_map(|d| compiled::diagnostic(d, &main, &texts))
            .collect();
        let pdf: Arc<[u8]> = report.out.pdf.as_slice().into();
        let mut built = Compiled::new(
            pdf,
            &report.out.page_hashes,
            diagnostics,
            uses(session),
            texts,
            session.reads(),
            origins,
        );
        built.warnings_pending = report.diagnostics_pending;
        if built.pages.is_empty() && built.diagnostics.iter().all(|d| !d.error) {
            let why = report
                .out
                .errors
                .first()
                .cloned()
                .unwrap_or_else(|| "The document has no pages".to_owned());
            built.diagnostics.push(Diagnostic {
                error: true,
                message: why,
                hints: String::new(),
                path: main,
                start: 0,
                end: 0,
            });
        }
        Ok(built)
    }

    /// The last build's diagnostics with its warnings, made now (an edit's build leaves them).
    pub fn warnings(&mut self, built: &Compiled) -> Option<Vec<Diagnostic>> {
        let main = self.main.clone()?;
        let (_, session) = self.session.as_mut()?;
        let all = session.diagnostics_now();
        Some(
            all.iter()
                .filter_map(|d| compiled::diagnostic(d, &main, &built.texts))
                .collect(),
        )
    }

    fn open(&self, main: &str, text: &str, engine: &'static str) -> Result<Session, String> {
        let job = job(main, engine, self.options.threads)?;
        let host = self.host(&job)?;
        let store: Arc<dyn Store> = self.store.clone();
        let text: Arc<str> = phitex_live::tex::chars(text.as_bytes()).into();
        Ok(Session::new(
            job,
            text,
            host,
            Some(store),
            Arc::new(Outputs::default()),
            Arc::new(Status::default()),
        ))
    }
}

impl LatexWorld {
    /// TeX Live when it is installed; else Shelf's packages, where downloads are allowed.
    fn host(&self, job: &Job) -> Result<Arc<dyn Host>, String> {
        let (name, kpse) = (job.engine.name, job.engine.kpse_engine);
        if let Some(tex_live) = TexLive::new(self.project.clone(), name, kpse, &self.options.cache)
        {
            return Ok(Arc::new(tex_live));
        }
        if !self.options.allow_downloads {
            return Err(
                "LaTeX needs TeX Live, and this computer has none: install TeX Live \
                        (texlive on most systems), or allow downloads in Settings to fetch \
                        LaTeX's packages as a document needs them."
                    .to_owned(),
            );
        }
        if job.engine.xetex() {
            return Err(
                "XeLaTeX needs TeX Live for its fonts: install TeX Live, or use \
                        pdfLaTeX (remove % !TEX program = xelatex)."
                    .to_owned(),
            );
        }
        let dir = self.options.cache.join("shelf").join(shelf::RELEASE);
        let fetch: Arc<dyn shelf::Fetch> = Arc::new(shelf::Web);
        let index = shelf::index(&dir, fetch.clone())?;
        let packs = Arc::new(shelf::Packs {
            index: index.clone(),
            dir,
            fetch,
        });
        let files = phitex_shelf::Files::new(index, packs, phitex_shelf::engine(kpse));
        Ok(Arc::new(shelf::ShelfHost {
            project: self.project.clone(),
            files: Arc::new(files),
        }))
    }
}

/// The job: the main file at its place under ROOT, built as a document (to the fixpoint of its
/// .aux, .toc and the bibliography's tools), its outputs in memory.
fn job(main: &str, engine: &str, threads: usize) -> Result<Job, String> {
    let jobname = std::path::Path::new(main)
        .file_stem()
        .map_or("main".into(), |s| s.to_string_lossy().into_owned());
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.as_secs());
    Ok(Job {
        engine: phitex_live::tex::engine(engine)?,
        ini: false,
        etex: false,
        file: main.to_owned(),
        path: Project::place(main),
        jobname,
        out_dir: PathBuf::from(ROOT),
        threads: Some(threads.max(1)),
        spec: None,
        wait_long: true,
        node_records: false,
        synctex: false,
        origins: true,
        recorder: false,
        shell_escape: false,
        pdf_date: i64::try_from(now).unwrap_or(0),
        fixpoint: true,
        cache_limit: None,
        edit_diagnostics: true,
        inputs: Vec::new(),
    })
}

/// The project files a session's builds read.
fn uses(session: &Session) -> HashSet<String> {
    session
        .watched()
        .paths
        .iter()
        .filter_map(|p| Project::path_of(p))
        .collect()
}

/// A main text's preamble: up to `\begin{document}` (all of it when it has none yet).
fn preamble(text: &str) -> &str {
    text.find("\\begin{document}").map_or(text, |i| &text[..i])
}
