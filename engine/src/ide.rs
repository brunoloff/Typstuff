//! Editing help: completions, and jumping from a click on a page to the source.

use std::num::NonZeroUsize;

use typst::World;
use typst::foundations::Value;
use typst::introspection::PagedPosition;
use typst::layout::{Abs, Point};
use typst::syntax::{FileId, Side, VirtualRoot};
use typst_ide::{CompletionKind, Definition, Jump};
use typst_layout::PagedDocument;

use crate::error::{Error, Result};
use crate::paths;
use crate::world::Project;

/// What a completion is, in the C interface's PT_COMPLETION_* order.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Kind {
    Syntax,
    Function,
    Type,
    Parameter,
    Constant,
    Path,
    Package,
    Label,
    Font,
    Symbol,
}

pub struct Completion {
    pub label: String,
    /// What is inserted, in Typst's snippet syntax.
    pub apply: String,
    pub detail: String,
    pub kind: Kind,
}

/// Completions at a UTF-16 position: the UTF-16 position they replace from, and the
/// completions; `None` when there is nothing to complete there.
pub type Completions = Option<(usize, Vec<Completion>)>;

pub fn complete(
    project: &Project,
    document: Option<&PagedDocument>,
    id: FileId,
    position: usize,
    explicit: bool,
) -> Result<Completions> {
    let source = project
        .files
        .source(id)
        .map_err(|_| Error::not_found(paths::display(id)))?;
    let cursor = source.lines().utf16_to_byte(position).ok_or_else(|| {
        Error::argument(format!(
            "position {position} outside 0..{}",
            source.lines().len_utf16()
        ))
    })?;
    let Some((from, completions)) =
        typst_ide::autocomplete(project, document, &source, cursor, explicit)
    else {
        return Ok(None);
    };
    let from = source.lines().byte_to_utf16(from).unwrap_or(position);
    Ok(Some((
        from,
        completions.into_iter().map(completion).collect(),
    )))
}

fn completion(completion: typst_ide::Completion) -> Completion {
    Completion {
        apply: completion
            .apply
            .unwrap_or_else(|| completion.label.clone())
            .to_string(),
        label: completion.label.to_string(),
        detail: completion
            .detail
            .map(|detail| detail.to_string())
            .unwrap_or_default(),
        kind: kind(&completion.kind),
    }
}

fn kind(kind: &CompletionKind) -> Kind {
    match kind {
        CompletionKind::Syntax => Kind::Syntax,
        CompletionKind::Func => Kind::Function,
        CompletionKind::Type => Kind::Type,
        CompletionKind::Param => Kind::Parameter,
        CompletionKind::Constant => Kind::Constant,
        CompletionKind::Path => Kind::Path,
        CompletionKind::Package => Kind::Package,
        CompletionKind::Label => Kind::Label,
        CompletionKind::Font => Kind::Font,
        CompletionKind::Symbol(_) => Kind::Symbol,
    }
}

/// Where a click at (x, y) points on a page lands in the project's files: a path and a UTF-16
/// position.
pub fn jump_from_click(
    project: &Project,
    document: &PagedDocument,
    page: usize,
    x: f64,
    y: f64,
) -> Result<(String, usize)> {
    if page >= document.pages().len() {
        return Err(Error::argument(format!(
            "page {page} of {}",
            document.pages().len()
        )));
    }
    if !x.is_finite() || !y.is_finite() {
        return Err(Error::argument("click outside the page"));
    }
    let position = PagedPosition {
        page: NonZeroUsize::new(page + 1).expect("page + 1 is not zero"),
        point: Point::new(Abs::pt(x), Abs::pt(y)),
    };
    let not_found = || Error::not_found("no source text there");
    let Some(Jump::File(id, byte)) = typst_ide::jump_from_click(project, document, &position)
    else {
        return Err(not_found());
    };
    // Only project files can be shown in the editor.
    if id.root() != &VirtualRoot::Project || project.source(id).is_err() {
        return Err(not_found());
    }
    let position = project.utf16_position(id, byte).ok_or_else(not_found)?;
    Ok((paths::display(id), position))
}

/// Where the item at a place in the source is defined (go to definition).
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Defined {
    /// In a project file: its path and the UTF-16 range of the definition.
    Place {
        path: String,
        start: usize,
        end: usize,
    },
    /// A whole project file (an include's or an import's path).
    File(String),
    /// In Typst's standard library, by name ("image", "table.cell").
    Std(String),
}

/// What the item at a UTF-16 position is defined as, or none (not a name, a reference or a
/// path; or defined outside the project, as in a package). A document (the last compile) is
/// needed for references to labels.
pub fn definition(
    project: &Project,
    document: Option<&PagedDocument>,
    id: FileId,
    position: usize,
) -> Result<Option<Defined>> {
    let source = project
        .files
        .source(id)
        .map_err(|_| Error::not_found(paths::display(id)))?;
    let cursor = source
        .lines()
        .utf16_to_byte(position)
        .ok_or_else(|| Error::argument(format!("position {position} outside the text")))?;
    let found = [Side::After, Side::Before]
        .into_iter()
        .find_map(|side| typst_ide::definition(project, document, &source, cursor, side));
    Ok(found.and_then(|found| defined(project, found)))
}

fn defined(project: &Project, found: Definition) -> Option<Defined> {
    let in_project = |id: FileId| id.root() == &VirtualRoot::Project && project.source(id).is_ok();
    match found {
        Definition::Span(span) => {
            let id = span.id().filter(|id| in_project(*id))?;
            let source = project.source(id).ok()?;
            let range = typst::syntax::LinkedNode::new(source.root())
                .find(span)?
                .range();
            Some(Defined::Place {
                path: paths::display(id),
                start: project.utf16_position(id, range.start)?,
                end: project.utf16_position(id, range.end)?,
            })
        }
        Definition::File(id) => in_project(id).then(|| Defined::File(paths::display(id))),
        Definition::Std(value) => match value {
            Value::Func(func) => func.name().map(str::to_string).map(Defined::Std),
            Value::Type(ty) => Some(Defined::Std(ty.short_name().to_string())),
            _ => None,
        },
    }
}
