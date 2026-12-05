//! The format bar's paragraph styles on LaTeX, over the lines a selection touches: headings
//! (`\section{…}`, `\subsection{…}`, `\subsubsection{…}`, `\paragraph{…}`), lists (`itemize`,
//! `enumerate`) and `quote`; each again (or body text) takes it off. Byte offsets.

use std::ops::Range;

use super::around::{Call, around};
use crate::format::{Command, Edit};

const HEADINGS: [&str; 4] = [
    "\\section",
    "\\subsection",
    "\\subsubsection",
    "\\paragraph",
];

/// The edit of a paragraph style; None for another command.
pub fn block_edit(text: &str, range: Range<usize>, command: Command) -> Option<Edit> {
    let calls = around(text, range.start).calls;
    let environment = |names: &[&str]| -> Option<Call> {
        calls
            .iter()
            .find(|c| c.environment && names.contains(&c.name.as_str()))
            .cloned()
    };
    let list = environment(&["itemize", "enumerate"]);
    match command {
        Command::Heading(level) => Some(headings(text, lines_of(text, &range), usize::from(level))),
        Command::Paragraph => Some(match list {
            Some(list) => unwrap(text, &list, true),
            None => headings(text, lines_of(text, &range), 0),
        }),
        Command::Bullet | Command::Numbered => {
            let name = if command == Command::Bullet {
                "itemize"
            } else {
                "enumerate"
            };
            Some(match list {
                Some(list) if list.name == name => unwrap(text, &list, true),
                Some(list) => rename(text, &list, name),
                None => wrapped(text, lines_of(text, &range), name, true),
            })
        }
        Command::Quote => Some(match environment(&["quote", "quotation"]) {
            Some(quote) => unwrap(text, &quote, false),
            None => wrapped(text, lines_of(text, &range), "quote", false),
        }),
        _ => None,
    }
}

/// The lines a selection touches, from the first's start to the last's end (a selection that
/// ends at a line's start leaves that line out).
fn lines_of(text: &str, range: &Range<usize>) -> Range<usize> {
    let mut end = range.end;
    if end > range.start && text[..end].ends_with('\n') {
        end -= 1;
    }
    let start = text[..range.start].rfind('\n').map_or(0, |i| i + 1);
    let end = text[end..].find('\n').map_or(text.len(), |i| end + i);
    start..end.max(start)
}

/// A line's words, without a heading's command or an item's `\item`.
fn plain(line: &str) -> (usize, String) {
    let trimmed = line.trim();
    if let Some(item) = trimmed.strip_prefix("\\item") {
        return (0, item.trim_start().to_owned());
    }
    for (i, name) in HEADINGS.iter().enumerate() {
        let rest = trimmed
            .strip_prefix(name)
            .map(|r| r.trim_start_matches('*'));
        if let Some(inner) = rest
            .and_then(|r| r.strip_prefix('{'))
            .and_then(|r| r.strip_suffix('}'))
        {
            return (i + 1, inner.to_owned());
        }
    }
    (0, trimmed.to_owned())
}

/// The lines as headings of `level`; already all that level (or level 0), as body text.
fn headings(text: &str, lines: Range<usize>, level: usize) -> Edit {
    let read: Vec<(usize, String)> = text[lines.clone()].split('\n').map(plain).collect();
    let all = read
        .iter()
        .all(|(l, words)| words.is_empty() || *l == level);
    let out: Vec<String> = read
        .into_iter()
        .map(|(_, words)| match HEADINGS.get(level.wrapping_sub(1)) {
            Some(name) if !all && !words.is_empty() => format!("{name}{{{words}}}"),
            _ => words,
        })
        .collect();
    replaced(lines, out.join("\n"))
}

/// The lines in an environment: a list's an item each (blank lines dropped, a tight list).
fn wrapped(text: &str, lines: Range<usize>, name: &str, items: bool) -> Edit {
    let body: Vec<String> = text[lines.clone()]
        .split('\n')
        .map(plain)
        .filter(|(_, words)| !items || !words.is_empty())
        .map(|(_, words)| {
            if items {
                format!("  \\item {words}")
            } else {
                words
            }
        })
        .collect();
    replaced(
        lines,
        format!("\\begin{{{name}}}\n{}\n\\end{{{name}}}", body.join("\n")),
    )
}

/// An environment taken off, its body kept: a list's items as paragraphs.
fn unwrap(text: &str, environment: &Call, items: bool) -> Edit {
    let whole = &text[environment.range.clone()];
    let mut start = whole.find('}').map_or(0, |i| i + 1);
    if whole[start..].starts_with('[') {
        start += whole[start..].find(']').map_or(0, |i| i + 1);
    }
    let end = whole.rfind("\\end").unwrap_or(whole.len()).max(start);
    let body = whole[start..end].trim_matches(['\n', ' ', '\t']);
    let out = if items {
        body.split("\\item")
            .map(str::trim)
            .filter(|p| !p.is_empty())
            .collect::<Vec<_>>()
            .join("\n\n")
    } else {
        body.to_owned()
    };
    replaced(environment.range.clone(), out)
}

/// A list made the other kind.
fn rename(text: &str, list: &Call, name: &str) -> Edit {
    let whole = &text[list.range.clone()];
    let renamed = whole
        .replacen(
            &format!("\\begin{{{}}}", list.name),
            &format!("\\begin{{{name}}}"),
            1,
        )
        .replace(
            &format!("\\end{{{}}}", list.name),
            &format!("\\end{{{name}}}"),
        );
    replaced(list.range.clone(), renamed)
}

/// An edit replacing `range` by `text`, all of it selected after.
fn replaced(range: Range<usize>, text: String) -> Edit {
    let start = range.start;
    Edit {
        selection: start..start + text.len(),
        range,
        text,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn applied(text: &str, at: usize, command: Command) -> String {
        let edit = block_edit(text, at..at, command).unwrap();
        let mut out = text.to_owned();
        out.replace_range(edit.range, &edit.text);
        out
    }

    #[test]
    fn headings_on_and_off() {
        assert_eq!(
            applied("Intro\nmore", 1, Command::Heading(1)),
            "\\section{Intro}\nmore"
        );
        assert_eq!(
            applied("\\section{Intro}\n", 3, Command::Heading(1)),
            "Intro\n"
        );
        assert_eq!(
            applied("\\section{Intro}", 3, Command::Heading(2)),
            "\\subsection{Intro}"
        );
        assert_eq!(applied("\\section*{Intro}", 3, Command::Paragraph), "Intro");
    }

    #[test]
    fn lists_and_quotes() {
        let text = "One\nTwo";
        let edit = block_edit(text, 0..text.len(), Command::Bullet).unwrap();
        assert_eq!(
            edit.text,
            "\\begin{itemize}\n  \\item One\n  \\item Two\n\\end{itemize}"
        );
        let list = "\\begin{itemize}\n  \\item One\n  \\item Two\n\\end{itemize}";
        assert_eq!(
            applied(list, list.find("One").unwrap(), Command::Bullet),
            "One\n\nTwo"
        );
        assert!(
            applied(list, list.find("One").unwrap(), Command::Numbered)
                .starts_with("\\begin{enumerate}")
        );
        assert_eq!(
            applied("Said.", 1, Command::Quote),
            "\\begin{quote}\nSaid.\n\\end{quote}"
        );
        let quote = "\\begin{quote}\nSaid.\n\\end{quote}";
        assert_eq!(
            applied(quote, quote.find("Said").unwrap(), Command::Quote),
            "Said."
        );
    }
}
