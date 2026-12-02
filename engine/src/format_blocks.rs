//! Paragraph formatting: headings, lists and quotes, for every line the selection touches.

use std::ops::Range;

use typst::syntax::{LinkedNode, SyntaxKind};

use crate::format::{Command, Edit, ancestors, callee, parse};

/// What a line starts with: its indentation, its heading or list marker, and where its text
/// starts (bytes into the line).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Marker {
    None,
    Heading(usize),
    Bullet,
    Numbered,
    Term,
}

struct Line<'a> {
    indent: &'a str,
    marker: Marker,
    rest: &'a str,
    /// The bytes before `rest` (indentation and marker).
    prefix: usize,
}

fn line(text: &str) -> Line<'_> {
    let indent_len = text.len() - text.trim_start_matches([' ', '\t']).len();
    let (indent, body) = text.split_at(indent_len);
    let equals = body.len() - body.trim_start_matches('=').len();
    let digits = body.len() - body.trim_start_matches(|c: char| c.is_ascii_digit()).len();
    let (marker, marker_len) = if equals > 0 && body[equals..].starts_with(' ') {
        (Marker::Heading(equals), equals + 1)
    } else if body.starts_with("- ") {
        (Marker::Bullet, 2)
    } else if body.starts_with("+ ") {
        (Marker::Numbered, 2)
    } else if digits > 0 && body[digits..].starts_with(". ") {
        (Marker::Numbered, digits + 2)
    } else if body.starts_with("/ ") {
        (Marker::Term, 2)
    } else {
        (Marker::None, 0)
    };
    let rest = &body[marker_len..];
    Line {
        indent,
        marker,
        rest: rest.trim_start_matches(' '),
        prefix: text.len() - rest.trim_start_matches(' ').len(),
    }
}

/// A paragraph command over the lines the selection touches.
pub fn block_edit(text: &str, selection: Range<usize>, command: Command) -> Option<Edit> {
    if command == Command::Quote {
        return quote(text, selection);
    }
    let start = text[..selection.start].rfind('\n').map_or(0, |i| i + 1);
    // A selection ending at a line's start does not take that line in.
    let last = if selection.end > selection.start && text[..selection.end].ends_with('\n') {
        selection.end - 1
    } else {
        selection.end
    };
    let end = text[last..].find('\n').map_or(text.len(), |i| last + i);
    let lines: Vec<Line> = text[start..end].split('\n').map(line).collect();
    let filled = || {
        lines
            .iter()
            .filter(|l| !l.rest.is_empty() || l.marker != Marker::None)
    };
    let all = |marker: Marker| filled().count() > 0 && filled().all(|l| l.marker == marker);
    // The cursor alone on an empty line (a new paragraph): the style goes on it, for what is
    // typed next.
    let lone_empty = lines.len() == 1 && filled().count() == 0;
    let new_prefix = |l: &Line| -> String {
        if l.rest.is_empty() && l.marker == Marker::None && !lone_empty {
            return l.indent.to_string();
        }
        match command {
            Command::Heading(n) if !all(Marker::Heading(n.into())) => {
                format!("{} ", "=".repeat(n.into()))
            }
            Command::Bullet if !all(Marker::Bullet) => format!("{}- ", l.indent),
            Command::Numbered if !all(Marker::Numbered) => format!("{}+ ", l.indent),
            Command::Heading(_) | Command::Paragraph => String::new(),
            _ => l.indent.to_string(),
        }
    };
    let prefixes: Vec<String> = lines.iter().map(new_prefix).collect();
    // Whether the lines are the list already (the command takes it off).
    let was_list = match command {
        Command::Bullet => all(Marker::Bullet),
        Command::Numbered => all(Marker::Numbered),
        _ => false,
    };
    let spacing = list_spacing(&lines, command, was_list);
    let (new_text, starts) = rebuild(&lines, &prefixes, &spacing);
    // The selection keeps its place in the text of its lines (a line taken out: where it was).
    let place = |at: usize| -> usize {
        let mut old = start;
        for (index, l) in lines.iter().enumerate() {
            let old_len = l.prefix + l.rest.len();
            if at <= old + old_len {
                if spacing[index].dropped {
                    return start + starts[index];
                }
                let into = at.saturating_sub(old + l.prefix);
                return start + starts[index] + prefixes[index].len() + into.min(l.rest.len());
            }
            old += old_len + 1;
        }
        start + new_text.len()
    };
    Some(Edit {
        range: start..end,
        selection: place(selection.start)..place(selection.end),
        text: new_text,
    })
}

/// What happens to a line's spacing: taken out, or a blank line put before it.
#[derive(Clone, Copy, Default)]
struct Spacing {
    dropped: bool,
    spaced: bool,
}

/// The blank lines around a list made or taken off. Paragraphs made into a list lose the blank
/// lines between them (a tight list, as items typed one after another are, not a loose one
/// spaced more); a list taken off becomes paragraphs again, a blank line between each, so that
/// its items do not run into one paragraph.
fn list_spacing(lines: &[Line], command: Command, was_list: bool) -> Vec<Spacing> {
    if !matches!(command, Command::Bullet | Command::Numbered) {
        return vec![Spacing::default(); lines.len()];
    }
    let filled = |l: &Line| !l.rest.is_empty() || l.marker != Marker::None;
    let first = lines.iter().position(filled);
    let last = lines.iter().rposition(filled);
    let inside = |i: usize| first.is_some_and(|f| f < i) && last.is_some_and(|e| i < e);
    lines
        .iter()
        .enumerate()
        .map(|(i, l)| Spacing {
            dropped: !was_list && inside(i) && !filled(l),
            spaced: was_list && i > 0 && filled(l) && filled(&lines[i - 1]),
        })
        .collect()
}

/// The lines' new text, and where each line starts in it (a line taken out: where the next
/// one starts).
fn rebuild(lines: &[Line], prefixes: &[String], spacing: &[Spacing]) -> (String, Vec<usize>) {
    let mut text = String::new();
    let mut starts = Vec::with_capacity(lines.len());
    let mut any = false;
    for ((l, prefix), space) in lines.iter().zip(prefixes).zip(spacing) {
        if space.dropped {
            starts.push(text.len() + usize::from(any));
            continue;
        }
        if any {
            text.push('\n');
        }
        if space.spaced {
            text.push('\n');
        }
        starts.push(text.len());
        text.push_str(prefix);
        text.push_str(l.rest);
        any = true;
    }
    (text, starts)
}

/// A block quote around the selection's lines, or the quote it is in taken off.
fn quote(text: &str, selection: Range<usize>) -> Option<Edit> {
    let tree = parse(text);
    let root = LinkedNode::new(&tree);
    for node in ancestors(&root, selection.start) {
        if node.kind() == SyntaxKind::FuncCall && callee(&node).as_deref() == Some("quote") {
            let body = node
                .children()
                .find(|c| c.kind() == SyntaxKind::Args)?
                .children()
                .find(|c| c.kind() == SyntaxKind::ContentBlock)?
                .range();
            let range = node.range();
            let start = if text[..range.start].ends_with('#') {
                range.start - 1
            } else {
                range.start
            };
            let content = text[body.start + 1..body.end - 1]
                .trim_matches('\n')
                .to_string();
            let offset = body.start
                + 1
                + (text[body.start + 1..body.end - 1].len()
                    - text[body.start + 1..body.end - 1]
                        .trim_start_matches('\n')
                        .len());
            let shift = |at: usize| start + at.saturating_sub(offset).min(content.len());
            return Some(Edit {
                range: start..range.end,
                selection: shift(selection.start)..shift(selection.end),
                text: content,
            });
        }
    }
    let start = text[..selection.start].rfind('\n').map_or(0, |i| i + 1);
    let end = text[selection.end..]
        .find('\n')
        .map_or(text.len(), |i| selection.end + i);
    let open = "#quote(block: true)[\n";
    Some(Edit {
        range: start..end,
        text: format!("{open}{}\n]", &text[start..end]),
        selection: selection.start + open.len()..selection.end + open.len(),
    })
}
