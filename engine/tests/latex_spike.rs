//! Phase 0 spike: PhiTeX's live session linked into the engine crate. A
//! tiny LaTeX document is built cold, one word is edited, and it is built
//! again; the PDF, the diagnostics and the glyph origins are checked, and
//! the timings printed (`cargo test --features latex -- --nocapture`).
//!
//! Needs TeX Live on the machine: kpathsea finds `latex.ini` and its files,
//! and PhiTeX makes the format itself on the first build.
#![cfg(feature = "latex")]

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex, MutexGuard, PoisonError};
use std::time::Instant;

use phitex_kpse::{Format, Kpse};
use phitex_live::host::{Host, Key, Sink, Store};
use phitex_live::session::{Job, Report, Session, Status};
use phitex_tex::Finder;

const HELLO: &str = "\\documentclass{article}\n\\begin{document}\nHello world\n\\end{document}\n";
const EDITED: &str =
    "\\documentclass{article}\n\\begin{document}\nGoodbye world\n\\end{document}\n";

fn lock<T>(m: &Mutex<T>) -> MutexGuard<'_, T> {
    m.lock().unwrap_or_else(PoisonError::into_inner)
}

/// kpathsea for `progname`, its `texmf.cnf` found beside `tex` on `PATH`
/// (as the CLI does for a development build).
fn kpse(progname: &str, engine: &str) -> Kpse {
    let dir = std::env::var_os("PATH")
        .and_then(|p| {
            std::env::split_paths(&p)
                .map(|d| d.join("tex"))
                .filter_map(|t| t.canonicalize().ok())
                .find(|t| t.is_file())
                .and_then(|t| t.parent().map(Path::to_path_buf))
        })
        .expect("TeX Live: no `tex` on PATH");
    Kpse::new(&dir, progname, engine)
}

/// TeX Live through kpathsea: TeX's files and the font side's.
struct TexLive(Mutex<Kpse>);

impl TexLive {
    /// Where the file a finder's key names is: the font side's in the
    /// format its extension names, TeX's in kpathsea's `tex` format.
    fn find(&self, key: &str) -> Option<PathBuf> {
        let (name, format) = match phitex_tex::font_name(key) {
            Some(name) => (name, font_format(name)),
            None => (key, Format::Tex),
        };
        let found = lock(&self.0).find_file(name.as_bytes(), format, false)?;
        Some(phitex_kpse::path_of(&found).to_path_buf())
    }
}

/// kpathsea's format for a font-side file, by its extension.
fn font_format(name: &str) -> Format {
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

impl Host for TexLive {
    fn locate(&self, name: &str) -> Option<PathBuf> {
        self.find(name)
    }
    fn locate_font(&self, name: &str) -> Option<PathBuf> {
        self.find(&format!("{}{name}", phitex_tex::FONT_KEY))
    }
    fn read(&self, path: &Path) -> Option<Vec<u8>> {
        std::fs::read(path).ok()
    }
    fn has_format_file(&self, name: &str) -> bool {
        self.find(name).is_some()
    }
    fn format_finder(&self) -> Option<Finder> {
        let tree = Arc::new(TexLive(Mutex::new(kpse("pdflatex", "pdftex"))));
        Some(Arc::new(move |name: &str| {
            let p = tree.find(name)?;
            let bytes = std::fs::read(&p).ok()?;
            Some((p.to_string_lossy().into_owned(), bytes))
        }))
    }
}

/// A format's evaluated state and the key it was stored with.
type KeptFormat = ([u8; 32], Vec<u8>);

/// The session's records and formats, in memory.
#[derive(Default)]
struct Kept {
    records: Mutex<HashMap<String, Vec<u8>>>,
    formats: Mutex<HashMap<String, KeptFormat>>,
}

impl Store for Kept {
    fn get(&self, key: Key<'_>) -> Option<Vec<u8>> {
        lock(&self.records).get(&format!("{key:?}")).cloned()
    }
    fn put(&self, key: Key<'_>, bytes: &[u8]) {
        lock(&self.records).insert(format!("{key:?}"), bytes.to_vec());
    }
    fn format(&self, name: &str) -> Option<KeptFormat> {
        lock(&self.formats).get(name).cloned()
    }
    fn put_format(&self, name: &str, key: &[u8; 32], bytes: &[u8]) {
        lock(&self.formats).insert(name.to_owned(), (*key, bytes.to_vec()));
    }
}

/// The outputs, in memory.
#[derive(Default)]
struct Outputs(Mutex<HashMap<String, Vec<u8>>>);

impl Sink for Outputs {
    fn begin(&self) -> Result<(), String> {
        Ok(())
    }
    fn put(&self, name: &str, bytes: &[u8], _hash: u64) -> Result<PathBuf, String> {
        lock(&self.0).insert(name.to_owned(), bytes.to_vec());
        Ok(PathBuf::from(name))
    }
    fn put_main(&self, name: &str, bytes: &Arc<Vec<u8>>, hash: u64) -> Result<PathBuf, String> {
        self.put(name, bytes, hash)
    }
    fn write(&self, name: &str, bytes: &[u8]) -> Result<(), String> {
        self.put(name, bytes, 0).map(|_| ())
    }
    fn remove(&self, name: &str) {
        lock(&self.0).remove(name);
    }
    fn get(&self, name: &str) -> Option<Vec<u8>> {
        lock(&self.0).get(name).cloned()
    }
    fn path(&self, name: &str) -> PathBuf {
        PathBuf::from(name)
    }
}

fn job(dir: &Path) -> Job {
    Job {
        engine: phitex_live::tex::engine("pdflatex").expect("pdflatex is an engine"),
        ini: false,
        etex: false,
        file: "doc.tex".into(),
        path: dir.join("doc.tex"),
        jobname: "doc".into(),
        out_dir: dir.to_path_buf(),
        threads: Some(4),
        spec: None,
        wait_long: true,
        node_records: false,
        synctex: false,
        origins: true,
        recorder: false,
        shell_escape: false,
        pdf_date: 0,
        fixpoint: true,
        cache_limit: None,
        edit_diagnostics: true,
        inputs: Vec::new(),
    }
}

fn session(text: &str, store: &Arc<Kept>) -> Session {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("latex_spike");
    std::fs::create_dir_all(&dir).expect("the spike's folder");
    std::fs::write(dir.join("doc.tex"), text).expect("the spike's main file");
    Session::new(
        job(&dir),
        Arc::from(text),
        Arc::new(TexLive(Mutex::new(kpse("pdflatex", "pdftex")))),
        Some(store.clone() as Arc<dyn Store>),
        Arc::new(Outputs::default()),
        Arc::new(Status::default()),
    )
}

/// One build, timed and printed; its diagnostics made now.
fn build(s: &mut Session, what: &str) -> (Report, Vec<phitex_tex::Diagnostic>) {
    let t = Instant::now();
    let r = s.build();
    s.wait_streamed();
    println!("{what}: {:.1} ms", t.elapsed().as_secs_f64() * 1e3);
    assert!(
        r.internal.is_none(),
        "{what}: the engine stopped: {:?}",
        r.internal
    );
    let diagnostics = s.diagnostics_now();
    (r, diagnostics)
}

/// The byte ranges of page 1's glyphs that fall inside `lo..hi` of the
/// main file.
fn glyphs_in(s: &Session, lo: u32, hi: u32) -> Vec<(u32, u32)> {
    let (files, page) = s.page_origins(0).expect("origins are kept");
    let page = page.expect("page 1 has origins");
    let main = files
        .iter()
        .position(|f| f.ends_with("doc.tex"))
        .expect("doc.tex is an origin");
    (0..page.len())
        .filter(|&i| page.file[i] as usize == main && !page.is_synth(i))
        .map(|i| (page.start[i], page.end[i]))
        .filter(|&(a, b)| a >= lo && b <= hi)
        .collect()
}

/// `word`'s byte range in `text`.
fn range_of(text: &str, word: &str) -> (u32, u32) {
    let at = text.find(word).expect("the word is in the text");
    let at = u32::try_from(at).expect("a small text");
    (at, at + u32::try_from(word.len()).expect("a short word"))
}

fn assert_one_clean_page(r: &Report, diagnostics: &[phitex_tex::Diagnostic], what: &str) {
    let (kind, pdf) = r.main_output().expect("an output");
    assert_eq!(kind, "pdf", "{what}");
    assert!(pdf.starts_with(b"%PDF-"), "{what}: not a PDF");
    assert_eq!(r.pages(), 1, "{what}: pages");
    assert!(r.out.errors.is_empty(), "{what}: errors {:?}", r.out.errors);
    assert!(
        diagnostics.is_empty(),
        "{what}: diagnostics {diagnostics:?}"
    );
}

#[test]
fn a_word_edited_is_rebuilt_and_its_glyphs_found() {
    let store = Arc::new(Kept::default());
    let mut s = session(HELLO, &store);
    let (r, d) = build(&mut s, "cold build (format made)");
    assert_one_clean_page(&r, &d, "cold");
    let (lo, hi) = range_of(HELLO, "world");
    assert_eq!(
        glyphs_in(&s, lo, hi).len(),
        5,
        "cold: the glyphs of `world`"
    );

    s.set_text(EDITED.to_owned());
    let (r, d) = build(&mut s, "warm edit (Hello -> Goodbye)");
    assert_one_clean_page(&r, &d, "edit");
    let (lo, hi) = range_of(EDITED, "world");
    let glyphs = glyphs_in(&s, lo, hi);
    assert_eq!(glyphs.len(), 5, "edit: the glyphs of `world`");
    assert_eq!(
        glyphs.first().map(|g| g.0),
        Some(lo),
        "edit: `w` at the word's start"
    );

    let mut again = session(EDITED, &store);
    let (r, d) = build(&mut again, "new session, format kept");
    assert_one_clean_page(&r, &d, "format kept");
}

#[test]
fn an_undefined_command_is_reported_at_its_place() {
    let text = HELLO.replace("Hello", "\\nosuchcommand Hello");
    let mut s = session(&text, &Arc::new(Kept::default()));
    let (r, d) = build(&mut s, "build with an error");
    assert!(!r.out.errors.is_empty(), "an error is reported");
    let (lo, hi) = range_of(&text, "\\nosuchcommand");
    let undefined = d
        .iter()
        .find(|d| d.message.contains("Undefined control sequence"))
        .unwrap_or_else(|| panic!("no diagnostic for the undefined command: {d:?}"));
    assert_eq!(undefined.severity, phitex_tex::Severity::Error);
    assert_eq!(undefined.line, 3);
    let (a, b) = undefined.range;
    assert!(
        a < hi as usize && b > lo as usize,
        "{a}..{b} misses {lo}..{hi}"
    );
}
