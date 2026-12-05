//! LaTeX documents built by PhiTeX (the `latex` feature, AGPL as a whole binary): a project's
//! files given to a live session, its builds' pages, diagnostics and PDF for the editor.
//!
//! The project's files are the editor's, in memory; TeX Live's are found by kpathsea. The
//! formats PhiTeX makes are kept on disk, in a folder the app gives (`Options::cache`).

mod compiled;
mod host;
mod label_place;
mod origins;
mod pages;
mod program;
mod shelf;
mod sink;
mod store;
mod world;
mod xetex;

pub use compiled::{Caret, Compiled, Diagnostic, Page};
pub use pages::Place;
pub use program::PROGRAMS;
pub use world::{LatexWorld, Options};
