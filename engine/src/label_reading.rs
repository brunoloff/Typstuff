//! What a reference to each label of a compiled document reads ("Equation 15", "Table 1"),
//! worked out as Typst's own `@label` does, with what the labelled element says (a figure's
//! caption, a heading's title), so that a label can be chosen by what it marks.

use std::collections::HashSet;

use typst::World;
use typst::comemo::Track;
use typst::engine::{Engine, Route, Sink, Traced};
use typst::foundations::{Content, Output, StyleChain, TargetElem, Value};
use typst::introspection::Introspector;
use typst::model::{FigureElem, Refable};
use typst::utils::Protected;
use typst_layout::PagedDocument;

/// A label of the document and what it marks.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LabelReading {
    pub name: String,
    /// What `@name` shows: the supplement and number ("Table 1"); empty when the element is
    /// not numbered (a reference to it would be an error) or is no element one can refer to.
    pub reading: String,
    /// The element's own text: a figure's caption, else its body.
    pub text: String,
}

/// Every label of the document, once each, in the document's order.
pub fn label_readings(world: &dyn World, document: &PagedDocument) -> Vec<LabelReading> {
    let introspector = document.introspector().as_ref() as &dyn Introspector;
    let traced = Traced::default();
    let mut sink = Sink::new();
    let mut engine = Engine {
        library: world.library(),
        world: world.track(),
        introspector: Protected::new(introspector.track()),
        traced: traced.track(),
        sink: sink.track_mut(),
        route: Route::default(),
    };
    let target = TargetElem::target.set(PagedDocument::target()).wrap();
    let library = world.library();
    let base = StyleChain::new(&library.styles);
    let styles = base.chain(&target);
    let mut seen = HashSet::new();
    let mut readings = Vec::new();
    for element in introspector.query_labelled() {
        let Some(label) = element.label() else {
            continue;
        };
        if !seen.insert(label) {
            continue;
        }
        readings.push(LabelReading {
            name: label.resolve().to_string(),
            reading: reading(&mut engine, &element, styles).unwrap_or_default(),
            text: own_text(&element),
        });
    }
    readings
}

/// What a reference to the element reads, as `@label` realizes it; None when it has no number.
fn reading(engine: &mut Engine, element: &Content, styles: StyleChain) -> Option<String> {
    let refable = element.with::<dyn Refable>()?;
    let numbering = refable.numbering()?.clone().trimmed();
    let location = element.location()?;
    let numbers = refable
        .counter()
        .display_at(engine, location, styles, &numbering, element.span())
        .ok()?;
    let supplement = refable.supplement().plain_text();
    let numbers = numbers.plain_text();
    Some(if supplement.is_empty() {
        numbers.to_string()
    } else {
        format!("{supplement} {numbers}")
    })
}

/// A figure's caption, else the element's body, else all its text (as Typst's own label
/// completions describe a label).
fn own_text(element: &Content) -> String {
    let caption = element
        .to_packed::<FigureElem>()
        .and_then(|figure| figure.caption.as_option().clone().flatten())
        .map(|caption| caption.body.clone());
    let body = || match element.get_by_name("body") {
        Ok(Value::Content(content)) => Some(content),
        _ => None,
    };
    caption
        .or_else(body)
        .unwrap_or_else(|| element.clone())
        .plain_text()
        .trim()
        .to_string()
}
