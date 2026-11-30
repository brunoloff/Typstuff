//! The AI assistant's requests as Typst knows them in PeerType: `ai` (a request to fill in, and
//! its proposal) and `ai-question` (a question and its thread), defined in Typst's library so
//! that a file needs no import (docs/ai.md). They are written in Typst and evaluated once.

use std::sync::LazyLock;

use typst::comemo::Track;
use typst::engine::{Route, Sink, Traced};
use typst::syntax::Source;
use typst::{Library, LibraryExt, World};

use crate::paths::project_file;
use crate::world::{Options, Project};

/// The definitions: a request shows as a dashed, purple-tinted box; its proposal as its text
/// marked in green; a question as a thread of questions and answers.
const PRELUDE: &str = r##"
#let ai-purple = rgb("#534AB7")
#let ai(..args) = {
  let parts = args.pos()
  if parts.len() < 2 {
    box(
      fill: rgb("#f3f0fb"),
      stroke: (paint: rgb("#7F77DD"), thickness: 0.6pt, dash: "dashed"),
      inset: (x: 3pt), outset: (y: 2pt), radius: 2pt,
      text(fill: rgb("#3C3489"), size: 0.9em)[AI: #parts.at(0, default: [])],
    )
  } else {
    highlight(fill: rgb("#e3f0d3"), extent: 1pt, parts.at(1))
  }
}
#let ai-question(..args) = {
  let parts = args.pos()
  block(
    width: 100%,
    fill: rgb("#f6f4fc"),
    stroke: (left: 2pt + rgb("#7F77DD")),
    inset: (x: 8pt, y: 6pt),
    radius: 2pt,
    text(size: 0.85em, {
      for (i, part) in parts.enumerate() {
        if i > 0 { parbreak() }
        text(fill: ai-purple, weight: "bold", if calc.even(i) [Question: ] else [AI: ])
        part
      }
    }),
  )
}
"##;

/// Typst's library with `ai` and `ai-question` in it (made once).
pub fn library() -> Library {
    static LIBRARY: LazyLock<Library> = LazyLock::new(make);
    LIBRARY.clone()
}

fn make() -> Library {
    let mut library = Library::default();
    let mut scratch = Project::with_library(&Options::default(), Library::default());
    let id = project_file("__peertype_ai__.typ").expect("a valid path");
    scratch.files.set_text(id, PRELUDE);
    let source = Source::new(id, PRELUDE.to_string());
    let traced = Traced::default();
    let mut sink = Sink::new();
    let route = Route::default();
    let world: &dyn World = &scratch;
    let module = typst_eval::eval(
        world.track(),
        scratch.library(),
        traced.track(),
        sink.track_mut(),
        route.track(),
        &source,
    );
    if let Ok(module) = module {
        for name in ["ai", "ai-question"] {
            if let Some(binding) = module.scope().get(name) {
                library
                    .global
                    .scope_mut()
                    .define(name, binding.read().clone());
            }
        }
    }
    library
}
