//! The LaTeX corpus's projects (tests/latex) in a LatexWorld, for the tests that build them:
//! `latex_world` here, and `latex_memory`, a binary of its own.
#![cfg(feature = "latex")]
#![allow(dead_code)] // each binary uses some

use std::path::{Path, PathBuf};
use std::time::Instant;

use typstuff_typst::latex::{Compiled, LatexWorld, Options};

pub fn corpus(project: &str) -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../tests/latex")
        .join(project)
}

/// A world with a corpus project's files, its main file main.tex.
pub fn world(project: &str) -> LatexWorld {
    let cache = Path::new(env!("CARGO_TARGET_TMPDIR")).join("latex-cache");
    let mut world = LatexWorld::new(Options {
        cache,
        threads: 2,
        allow_downloads: false,
        default_program: "pdflatex",
    });
    let root = corpus(project);
    for path in files(&root) {
        let name = path
            .strip_prefix(&root)
            .unwrap()
            .to_string_lossy()
            .into_owned();
        let bytes = std::fs::read(&path).unwrap();
        match String::from_utf8(bytes) {
            Ok(text) => world.set_text(&name, text),
            Err(bytes) => world.set_bytes(&name, bytes.into_bytes()),
        }
    }
    world.set_main("main.tex");
    world
}

pub fn files(dir: &Path) -> Vec<PathBuf> {
    let mut out = Vec::new();
    for entry in std::fs::read_dir(dir).unwrap().flatten() {
        let path = entry.path();
        if path.is_dir() {
            out.extend(files(&path));
        } else {
            out.push(path);
        }
    }
    out
}

pub fn build(world: &mut LatexWorld, what: &str) -> Compiled {
    let started = Instant::now();
    let built = world.compile().unwrap_or_else(|e| panic!("{what}: {e}"));
    println!(
        "{what}: {} pages in {:.0} ms",
        built.pages.len(),
        started.elapsed().as_secs_f64() * 1e3
    );
    let errors: Vec<_> = built.diagnostics.iter().filter(|d| d.error).collect();
    assert!(errors.is_empty(), "{what}: {errors:?}");
    assert!(!built.pages.is_empty(), "{what}: no pages");
    built
}
