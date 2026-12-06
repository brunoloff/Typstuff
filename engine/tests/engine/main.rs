//! The engine's integration tests, as one binary: each file a module (a test binary each linked
//! all of Typst, and PhiTeX with the `latex` feature, again: gigabytes in the target folder).
//! The LaTeX ones say `#![cfg(feature = "latex")]`; `common` is the position tests' fixtures.
//! tests/latex_memory.rs is a binary of its own too: it reads the process's resident memory.
//! tests/latex_no_texlive.rs stays a binary of its own: it takes TeX Live off the process's
//! `PATH`, which the tests running beside it here would see.

mod common;

mod ai_library;
mod aside;
mod caret;
mod caret_breaks;
mod caret_positions;
mod engine;
mod equation;
mod ffi;
mod ffi_positions;
mod footnote_caret;
mod format;
mod format_positions;
mod highlight_positions;
mod hit_positions;
mod inspect;
mod inspect_positions;
mod kept_equations;
mod label_place;
mod label_reading;
mod latex_ai;
mod latex_corpus;
mod latex_fixtures;
mod latex_spike;
mod latex_world;
mod link;
mod link_positions;
mod math_positions;
mod page_at;
mod relayout;
mod relayout_positions;
mod robust_positions;
mod selection;
mod selection_positions;
mod shown_errors;
mod string_hit;
mod table_pages;
