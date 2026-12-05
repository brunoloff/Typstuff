//! The outline from the tree: sections, beamer's frames, figures and tables by their captions,
//! labels, and the files a document brings in (`\input`, `\include`, `\subfile`).

use super::commands::section_rank;
use super::node::{Kind, Node};
use super::parse;
use super::text::plain;

/// What an outline entry is.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EntryKind {
    Heading,
    Figure,
    Label,
    /// A file brought in where the entry is; its text is the name as written.
    Include,
}

/// An entry: where it starts (bytes), its rank for headings (`\part` 1 … `\subparagraph` 7, a
/// frame 8), and its text.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Entry {
    pub kind: EntryKind,
    pub start: usize,
    pub level: i32,
    pub text: String,
    /// A beamer frame.
    pub slide: bool,
}

/// The outline of one file, in order.
pub fn outline(text: &str) -> Vec<Entry> {
    let root = parse(text);
    let mut out = Vec::new();
    walk(&root.children, text, &mut out);
    out
}

fn walk(nodes: &[Node], source: &str, out: &mut Vec<Entry>) {
    for node in nodes {
        match node.kind {
            Kind::Command => command(node, source, out),
            Kind::Environment => environment(node, source, out),
            _ => {}
        }
        if node.kind != Kind::Command {
            walk(&node.children, source, out);
        }
    }
}

fn command(node: &Node, source: &str, out: &mut Vec<Entry>) {
    let name = node.command_name(source).unwrap_or("");
    let last_group = || node.groups().last();
    let entry = |kind, level, text: String| Entry {
        kind,
        start: node.range.start,
        level,
        text,
        slide: false,
    };
    match name {
        "\\label" | "\\input" | "\\include" | "\\subfile" => {
            let kind = if name == "\\label" {
                EntryKind::Label
            } else {
                EntryKind::Include
            };
            if let Some(group) = node.groups().next() {
                out.push(entry(kind, 0, source[group.inside()].trim().to_owned()));
            }
        }
        "\\frametitle" => {}
        _ => {
            if let (Some(level), Some(title)) = (section_rank(name), last_group()) {
                out.push(entry(
                    EntryKind::Heading,
                    level,
                    plain(title.inner_children(), source),
                ));
            }
        }
    }
    for child in &node.children {
        walk(&child.children, source, out);
    }
}

/// A frame is a slide titled by `\begin{frame}{Title}` or its `\frametitle`; a figure or table
/// an entry by its caption.
fn environment(node: &Node, source: &str, out: &mut Vec<Entry>) {
    let name = node.environment_name(source).unwrap_or("");
    let start = node.range.start;
    if name == "frame" {
        let title = frame_title(node, source).unwrap_or_default();
        out.push(Entry {
            kind: EntryKind::Heading,
            start,
            level: 8,
            text: title,
            slide: true,
        });
    } else if matches!(
        name.trim_end_matches('*'),
        "figure" | "table" | "wrapfigure" | "wraptable"
    ) && let Some(caption) = find_command(&node.children, source, "\\caption")
    {
        let text = caption
            .groups()
            .last()
            .map(|g| plain(g.inner_children(), source));
        out.push(Entry {
            kind: EntryKind::Figure,
            start,
            level: 0,
            text: text.unwrap_or_default(),
            slide: false,
        });
    }
}

fn frame_title(frame: &Node, source: &str) -> Option<String> {
    let begin = frame.children.first()?;
    if let Some(title) = begin.groups().nth(1) {
        return Some(plain(title.inner_children(), source));
    }
    let title = find_command(&frame.children[1..], source, "\\frametitle")?;
    Some(plain(title.groups().last()?.inner_children(), source))
}

/// The first command of a name among nodes, depth first.
fn find_command<'a>(nodes: &'a [Node], source: &str, name: &str) -> Option<&'a Node> {
    nodes.iter().find_map(|node| {
        if node.kind == Kind::Command && node.command_name(source) == Some(name) {
            return Some(node);
        }
        find_command(&node.children, source, name)
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn read(text: &str) -> Vec<(EntryKind, i32, String)> {
        outline(text)
            .into_iter()
            .map(|e| (e.kind, e.level, e.text))
            .collect()
    }

    #[test]
    fn sections_figures_labels_and_includes() {
        let text = "\\chapter{One}\\label{ch:one}\n\\section*[S]{The \\emph{big} idea}\n\
                    \\begin{figure}\\centering\\caption[Short]{A cat}\\label{fig:cat}\\end{figure}\n\
                    \\include{chapters/two}\\input{intro.tex}\n% \\section{Commented}\n\
                    \\begin{verbatim}\\section{Verbatim}\\end{verbatim}";
        assert_eq!(
            read(text),
            [
                (EntryKind::Heading, 2, "One".to_owned()),
                (EntryKind::Label, 0, "ch:one".to_owned()),
                (EntryKind::Heading, 3, "The big idea".to_owned()),
                (EntryKind::Figure, 0, "A cat".to_owned()),
                (EntryKind::Label, 0, "fig:cat".to_owned()),
                (EntryKind::Include, 0, "chapters/two".to_owned()),
                (EntryKind::Include, 0, "intro.tex".to_owned()),
            ]
        );
    }

    #[test]
    fn frames_are_slides_titled_either_way() {
        let text = "\\section{Part}\\begin{frame}{First}x\\end{frame}\
                    \\begin{frame}[fragile]\\frametitle{Second}y\\end{frame}\\begin{frame}z\\end{frame}";
        let entries = outline(text);
        assert_eq!(entries.len(), 4);
        assert_eq!(
            (entries[1].text.as_str(), entries[1].slide, entries[1].level),
            ("First", true, 8)
        );
        assert_eq!(entries[2].text, "Second");
        assert_eq!(entries[3].text, "");
        assert_eq!(entries[1].start, text.find("\\begin{frame}").unwrap());
    }

    #[test]
    fn nothing_in_plain_text() {
        assert!(outline("just words").is_empty());
        assert!(outline("").is_empty());
    }
}
