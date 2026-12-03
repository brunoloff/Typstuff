//! The AI assistant's requests as Typst knows them in typstuff: `ai` (a request to fill in, and
//! its proposal) and `ai-question` (a question and its thread), defined in Typst's library so
//! that a file needs no import (docs/ai.md). They are written in Typst and evaluated once.

use std::sync::LazyLock;

use typst::comemo::Track;
use typst::engine::{Route, Sink, Traced};
use typst::syntax::Source;
use typst::{Library, LibraryExt, World};

use crate::paths::project_file;
use crate::world::{Options, Project};

/// The definitions: a request (or a question) shows as a small badge, light while it waits and
/// filled once the assistant has answered; a fill-in's proposal follows it, marked in green. The
/// request's own text is laid over its badge, invisible and squeezed to its width, so that a
/// click on the badge (and the cursor in that text) lands in the request: the dock under the
/// pages shows it to edit and send, with the answers.
const PRELUDE: &str = r##"
#let ai-purple = rgb("#534AB7")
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
#let ai-badge(prompt, question, answered) = context {
  let h = 0.95em.to-absolute()
  let ink = if answered { white } else { ai-purple }
  box(
    baseline: 0.14 * h, width: h, height: h, clip: true,
    radius: if question { 50% } else { 0.22 * h },
    fill: if answered { rgb("#7F77DD") } else { rgb("#eeedfe") },
    stroke: if answered { none } else { 0.6pt + rgb("#7F77DD") },
    {
      place(center + horizon, if question {
        text(size: 0.8 * h, weight: "bold", fill: ink, top-edge: "cap-height", bottom-edge: "baseline", "?")
      } else { ai-star(0.62 * h, ink) })
      place(top + left, ai-target(prompt, h))
    },
  )
}
#let ai(..args) = {
  let parts = args.pos()
  ai-badge(parts.at(0, default: []), false, parts.len() > 1)
  if parts.len() > 1 {
    h(0.2em)
    highlight(fill: rgb("#e3f0d3"), extent: 1pt, parts.at(1))
  }
}
#let ai-question(..args) = {
  let parts = args.pos()
  ai-badge(parts.at(0, default: []), true, parts.len() > 1 and calc.even(parts.len()))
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
