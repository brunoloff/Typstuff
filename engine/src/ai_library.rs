//! The AI assistant's requests as Typst knows them in typstuff: `ai` (a question and its
//! thread, shown as a badge) and `ai-conversation` (questions and answers typeset on the page),
//! defined in Typst's library so that a file needs no import (docs/ai.md). They are written in
//! Typst and evaluated once.

use std::sync::LazyLock;

use typst::comemo::Track;
use typst::engine::{Route, Sink, Traced};
use typst::syntax::Source;
use typst::{Library, LibraryExt, World};

use crate::paths::project_file;
use crate::world::{Options, Project};

/// The definitions: a question shows as a small badge, light while it waits and filled once
/// answered. Its own text is laid over the badge, invisible and squeezed to its width, so that a
/// click on the badge (and the cursor in that text) lands in the request: the dock under the
/// pages shows it to edit and send, with the answers. A conversation is a block on the page:
/// each question, then its answer.
const PRELUDE: &str = r##"
#let ai-purple = rgb("#534AB7")
#let ai-light = rgb("#7F77DD")
#let ai-star(s, paint) = {
  let c = s / 2
  let r = s * 0.16
  polygon(fill: paint, (c, 0pt), (c + r, c - r), (s, c), (c + r, c + r),
    (c, s), (c - r, c + r), (0pt, c), (c - r, c - r))
}
#let ai-target(prompt, h) = context {
  let body = text(size: h, top-edge: h, bottom-edge: 0pt, fill: rgb(0, 0, 0, 0), prompt)
  let w = measure(body).width
  if w > 0pt {
    scale(x: h / w * 100%, origin: top + left, box(width: w, height: h, body))
  }
}
#let ai(..args) = context {
  let parts = args.pos()
  let answered = parts.len() > 1 and calc.even(parts.len())
  let h = 0.95em.to-absolute()
  box(
    baseline: 0.14 * h, width: h, height: h, clip: true, radius: 0.22 * h,
    fill: if answered { ai-light } else { rgb("#eeedfe") },
    stroke: if answered { none } else { 0.6pt + ai-light },
    {
      place(center + horizon, ai-star(0.62 * h, if answered { white } else { ai-purple }))
      place(top + left, ai-target(parts.at(0, default: []), h))
    },
  )
}
#let ai-conversation(..args) = {
  let parts = args.pos()
  let label(question) = text(size: 0.75em, weight: "bold", fill: if question { luma(110) } else { ai-purple },
    if question [You] else [#box(ai-star(0.8em, ai-purple), baseline: 0.1em) AI])
  let faint(body) = text(fill: luma(140), style: "italic", body)
  let rows = ()
  for (i, part) in parts.enumerate() {
    let question = calc.even(i)
    let shown = if question and i == 0 and part == [] { faint[Ask a question…] } else { part }
    rows += (label(question), shown)
  }
  if calc.odd(parts.len()) and parts.at(0, default: []) != [] {
    rows += (label(false), faint[No answer yet.])
  }
  block(
    width: 100%, breakable: true, radius: 3pt, inset: (x: 10pt, y: 8pt),
    fill: rgb("#f7f6fd"), stroke: (left: 2pt + ai-light),
    grid(columns: (auto, 1fr), column-gutter: 10pt, row-gutter: 9pt, align: (right + top, left), ..rows),
  )
}
"##;

/// Typst's library with `ai` and `ai-conversation` in it (made once).
pub fn library() -> Library {
    static LIBRARY: LazyLock<Library> = LazyLock::new(make);
    LIBRARY.clone()
}

fn make() -> Library {
    let mut library = Library::default();
    let mut scratch = Project::with_library(&Options::default(), Library::default());
    let id = project_file("__typstuff_ai__.typ").expect("a valid path");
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
        for name in ["ai", "ai-conversation"] {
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
