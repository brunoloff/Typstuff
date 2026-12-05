//! The bytes PhiTeX keeps: the formats it made, on disk in a folder of the app's data (so that
//! a start takes a moment, not the seconds a format takes), and a document's records in memory
//! for the session (PhiTeX names them by the document's own keys, which projects share).

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::{Mutex, PoisonError};

use phitex_live::host::{Key, Store};

/// Formats in `<dir>/formats/<name>` (their key, 32 bytes, then the format); records in memory.
pub struct Kept {
    dir: PathBuf,
    records: Mutex<HashMap<String, Vec<u8>>>,
}

impl Kept {
    pub fn new(dir: &Path) -> Self {
        Self {
            dir: dir.to_path_buf(),
            records: Mutex::default(),
        }
    }

    fn format_file(&self, name: &str) -> PathBuf {
        let safe: String = name
            .chars()
            .map(|c| if c.is_ascii_alphanumeric() { c } else { '_' })
            .collect();
        self.dir.join("formats").join(safe)
    }

    fn records(&self) -> std::sync::MutexGuard<'_, HashMap<String, Vec<u8>>> {
        self.records.lock().unwrap_or_else(PoisonError::into_inner)
    }
}

/// Writes whole or not at all: a temporary file renamed over the old one. A failure leaves the
/// old bytes, said on the terminal (the store is a cache: a lost write costs a rebuild).
fn write(path: &Path, parts: &[&[u8]]) {
    let Some(dir) = path.parent() else { return };
    let tmp = path.with_extension("tmp");
    let written = std::fs::create_dir_all(dir)
        .and_then(|()| std::fs::write(&tmp, parts.concat()))
        .and_then(|()| std::fs::rename(&tmp, path));
    if let Err(error) = written {
        eprintln!(
            "typstuff: LaTeX's cache could not keep {}: {error}",
            path.display()
        );
        let _ = std::fs::remove_file(&tmp);
    }
}

impl Store for Kept {
    fn get(&self, key: Key<'_>) -> Option<Vec<u8>> {
        self.records().get(&format!("{key:?}")).cloned()
    }

    fn put(&self, key: Key<'_>, bytes: &[u8]) {
        self.records().insert(format!("{key:?}"), bytes.to_vec());
    }

    fn remove(&self, key: Key<'_>) {
        self.records().remove(&format!("{key:?}"));
    }

    fn format(&self, name: &str) -> Option<([u8; 32], Vec<u8>)> {
        let mut bytes = std::fs::read(self.format_file(name)).ok()?;
        let key: [u8; 32] = bytes.get(..32)?.try_into().ok()?;
        bytes.drain(..32);
        Some((key, bytes))
    }

    fn put_format(&self, name: &str, key: &[u8; 32], bytes: &[u8]) {
        write(&self.format_file(name), &[key, bytes]);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn keeps_formats_on_disk_and_records_for_the_session() {
        let dir = std::env::temp_dir().join(format!("typstuff-kept-{}", std::process::id()));
        let kept = Kept::new(&dir);
        kept.put_format("pdflatex", &[7; 32], b"state");
        kept.put(Key::Doc("wkeys"), b"record");
        assert_eq!(kept.get(Key::Doc("wkeys")), Some(b"record".to_vec()));
        let again = Kept::new(&dir);
        assert_eq!(again.format("pdflatex"), Some(([7; 32], b"state".to_vec())));
        assert_eq!(again.format("xelatex"), None);
        assert_eq!(
            again.get(Key::Doc("wkeys")),
            None,
            "records are a session's"
        );
        kept.remove(Key::Doc("wkeys"));
        assert_eq!(kept.get(Key::Doc("wkeys")), None);
        let _ = std::fs::remove_dir_all(dir);
    }
}
