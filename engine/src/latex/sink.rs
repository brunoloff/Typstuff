//! Where a build's outputs go: memory. The editor shows the PDF; nothing is written next to the
//! project (an export writes the PDF where it is asked).

use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::{Arc, Mutex, PoisonError};

use phitex_live::host::Sink;

use super::host::Project;

/// The outputs by name.
#[derive(Default)]
pub struct Outputs(Mutex<HashMap<String, Vec<u8>>>);

impl Outputs {
    fn lock(&self) -> std::sync::MutexGuard<'_, HashMap<String, Vec<u8>>> {
        self.0.lock().unwrap_or_else(PoisonError::into_inner)
    }
}

impl Sink for Outputs {
    fn begin(&self) -> Result<(), String> {
        Ok(())
    }
    fn put(&self, name: &str, bytes: &[u8], _hash: u64) -> Result<PathBuf, String> {
        self.lock().insert(name.to_owned(), bytes.to_vec());
        Ok(Project::place(name))
    }
    fn put_main(&self, name: &str, bytes: &Arc<Vec<u8>>, hash: u64) -> Result<PathBuf, String> {
        self.put(name, bytes, hash)
    }
    fn write(&self, name: &str, bytes: &[u8]) -> Result<(), String> {
        self.put(name, bytes, 0).map(|_| ())
    }
    fn remove(&self, name: &str) {
        self.lock().remove(name);
    }
    fn get(&self, name: &str) -> Option<Vec<u8>> {
        self.lock().get(name).cloned()
    }
    fn path(&self, name: &str) -> PathBuf {
        Project::place(name)
    }
    fn here(&self) -> PathBuf {
        PathBuf::from(super::host::ROOT)
    }
}
