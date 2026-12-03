//! Compiling a project into pages, with its diagnostics mapped to paths and UTF-16 ranges.

use std::collections::HashMap;

use typst::diag::{Severity, SourceDiagnostic, Warned};
use typst::syntax::{DiagSpan, FileId, Source, VirtualRoot};
use typst::{World, WorldExt};
use typst_layout::PagedDocument;

use crate::error::{Error, Result};
use crate::paths;
use crate::shown_errors::{Insertion, mark, real_byte, stretch_for};
use crate::world::Project;

/// How many compiles an unused memoized result survives (as in typst-cli's watch mode).
const CACHE_MAX_AGE: usize = 10;

/// An error or a warning, placed in the project's files.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Diagnostic {
    pub is_error: bool,
    pub message: String,
    /// Hints, joined with "\n".
    pub hints: String,
    /// The file it points into, or "" when it has no place.
    pub path: String,
    /// UTF-16 range in the file.
    pub start: usize,
    pub end: usize,
}

/// The outcome of a compile: the document if it succeeded, and the diagnostics either way.
pub struct Compiled {
    pub document: Option<PagedDocument>,
    pub diagnostics: Vec<Diagnostic>,
    /// The project's text files as they were compiled, by path (sharing their text with the
    /// project), so that places in the document match them even after further edits.
    pub sources: HashMap<String, Source>,
    /// The project's files the compile read (the main file, what it includes, imports, reads
    /// as data or images), by path, in order.
    pub used: Vec<String>,
    /// When the project does not compile: the document is of a copy with its errors shown as
    /// code, and these are the UTF-16 insertions that made each file's copy (position in the
    /// real text, length), in order. `sources` are then the copies.
    pub marked: HashMap<String, Vec<(usize, usize)>>,
    /// The errors as Typst gave them (for showing them as code).
    pub errors: Vec<SourceDiagnostic>,
}

/// How many times errors are shown as code and compiled again (showing one as code can make
/// another, such as a use of a name whose definition it was).
const MARKING_ROUNDS: usize = 4;

/// Compiles the project's main file; when it has errors, also a copy with them shown as code
/// (see `shown_errors`), whose document is the one returned, with the real text's diagnostics.
pub fn compile(project: &mut Project) -> Result<Compiled> {
    let first = compile_once(project)?;
    if first.document.is_some() {
        return Ok(first);
    }
    let mut originals: HashMap<FileId, String> = HashMap::new();
    let mut stretches: HashMap<FileId, Vec<std::ops::Range<usize>>> = HashMap::new();
    let mut insertions: HashMap<FileId, Vec<Insertion>> = HashMap::new();
    let mut errors = first.errors.clone();
    let mut shown = None;
    for _ in 0..MARKING_ROUNDS {
        let mut grew = false;
        for diag in &errors {
            let Some(id) = diag.span.id() else { continue };
            let Some(range) = project.range(diag.span) else {
                continue;
            };
            let Ok(current) = project.files.source(id) else {
                continue;
            };
            let real = originals
                .entry(id)
                .or_insert_with(|| current.text().to_string())
                .clone();
            // In the copy, the range is of the copy's text: back to the real text.
            let known = insertions.get(&id).map(Vec::as_slice).unwrap_or_default();
            let (Some(start), Some(end)) =
                (real_byte(known, range.start), real_byte(known, range.end))
            else {
                continue;
            };
            let real_source = Source::new(id, real);
            stretches
                .entry(id)
                .or_default()
                .push(stretch_for(&real_source, start..end));
            grew = true;
        }
        if !grew {
            break;
        }
        for (id, ranges) in &stretches {
            let (text, made) = mark(&originals[id], ranges);
            project.files.set_text(*id, &text);
            insertions.insert(*id, made);
        }
        let attempt = compile_once(project)?;
        if attempt.document.is_some() {
            shown = Some(attempt);
            break;
        }
        errors = attempt.errors;
    }
    for (id, text) in &originals {
        project.files.set_text(*id, text);
    }
    let Some(shown) = shown else {
        return Ok(first);
    };
    let marked = insertions
        .iter()
        .map(|(id, made)| {
            let real = &originals[id];
            let utf16 = |byte: usize| real[..byte].encode_utf16().count();
            let list = made
                .iter()
                .map(|i| (utf16(i.at), i.text.encode_utf16().count()))
                .collect();
            (paths::display(*id), list)
        })
        .collect();
    Ok(Compiled {
        document: shown.document,
        diagnostics: first.diagnostics,
        sources: shown.sources,
        used: shown.used,
        marked,
        errors: first.errors,
    })
}

fn compile_once(project: &mut Project) -> Result<Compiled> {
    let main = project.main();
    if !project.files.contains(main) {
        return Err(Error::not_found(format!(
            "main file {}",
            paths::display(main)
        )));
    }
    project.reset_time();
    project.take_read(); // from here on, what this compile reads
    let known = project.known.take();
    let Warned { output, warnings } = known
        .and_then(|known| crate::relayout::compile_from(&*project, known))
        .unwrap_or_else(|| typst::compile::<PagedDocument>(&*project));
    let mut used: Vec<String> = project
        .take_read()
        .into_iter()
        .map(paths::display)
        .collect();
    used.sort();
    typst::comemo::evict(CACHE_MAX_AGE);
    if let Ok(document) = &output {
        project.known = Some(document.introspector().clone());
    }

    let (document, errors) = match output {
        Ok(document) => (Some(document), Vec::new()),
        Err(errors) => (None, errors.to_vec()),
    };
    let diagnostics = errors
        .iter()
        .chain(&warnings)
        .map(|diag| diagnostic(project, diag))
        .collect();
    let sources = project
        .files
        .sources()
        .map(|source| (paths::display(source.id()), source.clone()))
        .collect();
    Ok(Compiled {
        document,
        diagnostics,
        sources,
        used,
        marked: HashMap::new(),
        errors,
    })
}

fn diagnostic(project: &Project, diag: &SourceDiagnostic) -> Diagnostic {
    let mut hints: Vec<String> = diag.hints.iter().map(|hint| hint.v.to_string()).collect();
    let span = project_span(diag);
    if span != diag.span
        && let Some(id) = diag.span.id()
    {
        hints.push(format!(
            "It comes from the package's file {}.",
            paths::display(id)
        ));
    }
    let (path, start, end) = place(project, span);
    Diagnostic {
        is_error: diag.severity == Severity::Error,
        message: diag.message.to_string(),
        hints: hints.join("\n"),
        path,
        start,
        end,
    }
}

/// Whether a span points into a package's file.
fn in_package(span: DiagSpan) -> bool {
    span.id()
        .is_some_and(|id| matches!(id.root(), VirtualRoot::Package(_)))
}

/// The span to show a diagnostic at. One in a package's file goes where the project calls
/// into the package (the innermost call of its trace in a project file): the project's text is
/// what can be changed, and a package's file is not opened. Without such a call (a template's
/// warning has no trace), it stays in the package's file.
fn project_span(diag: &SourceDiagnostic) -> DiagSpan {
    if !in_package(diag.span) {
        return diag.span;
    }
    diag.trace
        .iter()
        .map(|point| DiagSpan::from(point.span))
        .find(|span| span.id().is_some() && !in_package(*span))
        .unwrap_or(diag.span)
}

/// Where a span points: its file and UTF-16 range, or ("", 0, 0) when it has no place.
fn place(project: &Project, span: DiagSpan) -> (String, usize, usize) {
    let (Some(id), Some(range)) = (span.id(), project.range(span)) else {
        return (String::new(), 0, 0);
    };
    let start = project.utf16_position(id, range.start);
    let end = project.utf16_position(id, range.end);
    match (start, end) {
        (Some(start), Some(end)) => (paths::display(id), start, end),
        _ => (paths::display(id), 0, 0),
    }
}
