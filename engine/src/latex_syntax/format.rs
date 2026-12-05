//! The format bar on LaTeX: what styles are in effect at a place (from the commands and
//! environments around it) and the edits that switch them on or off: `\textbf{…}`, `\emph{…}`,
//! `\underline{…}`, `\sout{…}` (ulem), `\hl{…}` (soul), `\texttt{…}`, `\textsuperscript{…}`,
//! `\textsubscript{…}`, `$…$`, `\[ … \]` and `\footnote{}`. The paragraph styles are in
//! `format_blocks`. Byte offsets; the types are Typst's format bar's (crate::format).

use std::ops::Range;

use super::around::{Around, around};
use super::context::{Mode as TexMode, context_at};
use super::format_blocks::block_edit;
use crate::format::{Command, Edit, Mode, Styles};

/// A LaTeX edit and the package it needs loaded, if any ("ulem" for `\sout`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LatexEdit {
    pub edit: Edit,
    pub package: Option<&'static str>,
}

/// The command an inline style writes, the others that are the same style, and its package.
fn inline_command(
    command: Command,
) -> Option<(&'static str, &'static [&'static str], Option<&'static str>)> {
    Some(match command {
        Command::Bold => ("\\textbf", &[], None),
        Command::Italic => ("\\emph", &["\\textit"], None),
        Command::Underline => ("\\underline", &["\\uline"], None),
        Command::Strike => ("\\sout", &[], Some("ulem")),
        Command::Highlight => ("\\hl", &[], Some("soul")),
        Command::Code => ("\\texttt", &[], None),
        Command::Superscript => ("\\textsuperscript", &[], None),
        Command::Subscript => ("\\textsubscript", &[], None),
        _ => return None,
    })
}

/// The styles in effect at a place.
pub fn styles_at(text: &str, at: usize) -> Styles {
    let found = around(text, at);
    let mut styles = Styles {
        mode: match context_at(text, at).mode {
            TexMode::Prose => Mode::Markup,
            TexMode::Math => Mode::Math,
            TexMode::Verbatim | TexMode::Comment => Mode::Raw,
        },
        ..Styles::default()
    };
    if let Some(math) = &found.math {
        styles.math = !math.block;
        styles.display_math = math.block;
    }
    for call in &found.calls {
        style_of(&mut styles, &call.name, call.environment);
    }
    styles
}

fn style_of(styles: &mut Styles, name: &str, environment: bool) {
    if environment {
        match name {
            "quote" | "quotation" => styles.quote = true,
            "itemize" if styles.list == 0 => styles.list = 1,
            "enumerate" if styles.list == 0 => styles.list = 2,
            "description" if styles.list == 0 => styles.list = 3,
            _ => {}
        }
        return;
    }
    match name {
        "\\textbf" => styles.bold = true,
        "\\emph" | "\\textit" => styles.italic = true,
        "\\underline" | "\\uline" => styles.underline = true,
        "\\sout" => styles.strike = true,
        "\\hl" => styles.highlight = true,
        "\\texttt" => styles.code = true,
        "\\textsuperscript" => styles.superscript = true,
        "\\textsubscript" => styles.subscript = true,
        "\\href" | "\\url" | "\\hyperref" => styles.link = true,
        "\\footnote" => styles.footnote = true,
        _ => styles.heading = styles.heading.max(heading_level(name)),
    }
}

/// The level the format bar gives a heading command (`\section` 1), or 0.
pub fn heading_level(name: &str) -> usize {
    match name.trim_end_matches('*') {
        "\\section" => 1,
        "\\subsection" => 2,
        "\\subsubsection" => 3,
        "\\paragraph" => 4,
        _ => 0,
    }
}

/// The edit a format command makes on the selection `range`; None where it does not apply (in
/// math, verbatim text or a comment, for a style not on there).
pub fn apply(text: &str, range: Range<usize>, command: Command) -> Option<LatexEdit> {
    let found = around(text, range.start);
    let markup = context_at(text, range.start).mode == TexMode::Prose;
    if let Some((name, same, package)) = inline_command(command) {
        if let Some(off) = unwrap_command(text, &found, name, same, &range) {
            return Some(LatexEdit {
                edit: off,
                package: None,
            });
        }
        let edit = markup.then(|| wrap(text, range, &format!("{name}{{"), "}"))?;
        return Some(LatexEdit { edit, package });
    }
    let edit = match command {
        Command::Math | Command::DisplayMath => math_edit(text, &found, range, command, markup)?,
        Command::Footnote => footnote(text, &found, range, markup)?,
        Command::Link => return None,
        _ => block_edit(text, range, command)?,
    };
    Some(LatexEdit {
        edit,
        package: None,
    })
}

/// The style switched off: the command around the selection's start goes, its content stays;
/// with the cursor at the content's end, the cursor only goes past the command (typing on goes
/// on unstyled).
fn unwrap_command(
    text: &str,
    found: &Around,
    name: &str,
    same: &[&str],
    range: &Range<usize>,
) -> Option<Edit> {
    let call = found
        .calls
        .iter()
        .find(|c| !c.environment && (c.name == name || same.contains(&c.name.as_str())))?;
    let open = text[call.range.clone()].find('{')? + call.range.start + 1;
    let close = if text[..call.range.end].ends_with('}') {
        call.range.end - 1
    } else {
        call.range.end
    };
    if range.is_empty() && range.start == close && close > open {
        return Some(Edit {
            range: range.clone(),
            text: String::new(),
            selection: call.range.end..call.range.end,
        });
    }
    let content = &text[open..close];
    let shift = open - call.range.start;
    let selection = range.start.saturating_sub(shift).max(call.range.start)
        ..range
            .end
            .saturating_sub(shift)
            .max(call.range.start)
            .min(call.range.start + content.len());
    Some(Edit {
        range: call.range.clone(),
        text: content.to_owned(),
        selection,
    })
}

/// The selection (else the word at the cursor) wrapped: its outer spaces left out, the
/// selection then its content.
fn wrap(text: &str, range: Range<usize>, open: &str, close: &str) -> Edit {
    let mut range = if range.is_empty() {
        word_at(text, range.start)
    } else {
        range
    };
    let inner = &text[range.clone()];
    range.start += inner.len() - inner.trim_start().len();
    range.end = range
        .start
        .max(range.end - (inner.len() - inner.trim_end().len()));
    let content = &text[range.clone()];
    let start = range.start + open.len();
    Edit {
        text: format!("{open}{content}{close}"),
        selection: start..start + content.len(),
        range,
    }
}

/// The word around a position (letters and digits), or the empty range there.
fn word_at(text: &str, at: usize) -> Range<usize> {
    let word = |c: char| c.is_alphanumeric();
    let start = text[..at]
        .char_indices()
        .rev()
        .take_while(|&(_, c)| word(c))
        .last()
        .map_or(at, |(i, _)| i);
    let end = text[at..]
        .char_indices()
        .find(|&(_, c)| !word(c))
        .map_or(text.len(), |(i, _)| at + i);
    if start < at && at < end {
        start..end
    } else {
        at..at
    }
}

/// Inline or display math: off around the selection when it is that kind, else on.
fn math_edit(
    text: &str,
    found: &Around,
    range: Range<usize>,
    command: Command,
    markup: bool,
) -> Option<Edit> {
    let block = command == Command::DisplayMath;
    if let Some(math) = found.math.as_ref().filter(|m| m.block == block) {
        let content = text[math.inside.clone()].trim().to_owned();
        let start = math.range.start;
        return Some(Edit {
            range: math.range.clone(),
            selection: start..start + content.len(),
            text: content,
        });
    }
    let (open, close) = if block { ("\\[ ", " \\]") } else { ("$", "$") };
    markup.then(|| {
        wrap(
            text,
            if range.is_empty() {
                range.start..range.start
            } else {
                range
            },
            open,
            close,
        )
    })
}

/// An empty footnote after the selection (the words stay), the cursor in it; in a footnote,
/// the cursor goes past it.
fn footnote(text: &str, found: &Around, range: Range<usize>, markup: bool) -> Option<Edit> {
    if let Some(call) = found.calls.iter().find(|c| c.name == "\\footnote") {
        let end = call.range.end;
        return Some(Edit {
            range: range.clone(),
            text: text[range].to_owned(),
            selection: end..end,
        });
    }
    let at = range.end;
    let inside = at + "\\footnote{".len();
    markup.then(|| Edit {
        range: at..at,
        text: "\\footnote{}".to_owned(),
        selection: inside..inside,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn applied(text: &str, range: Range<usize>, command: Command) -> (String, String) {
        let edit = apply(text, range, command).unwrap().edit;
        let mut out = text.to_owned();
        out.replace_range(edit.range.clone(), &edit.text);
        let selected = out[edit.selection.clone()].to_owned();
        (out, selected)
    }

    #[test]
    fn styles_from_the_commands_around() {
        let text = "\\begin{itemize}\\item \\textbf{a \\emph{b}} $x$\\end{itemize} \\section{T}";
        let s = styles_at(text, text.find("b}").unwrap());
        assert!(s.bold && s.italic && s.list == 1 && s.mode == Mode::Markup);
        assert!(styles_at(text, text.find("x$").unwrap()).math);
        assert_eq!(styles_at(text, text.find("T}").unwrap()).heading, 1);
    }

    #[test]
    fn inline_styles_on_and_off() {
        assert_eq!(
            applied("a word here", 2..6, Command::Bold),
            ("a \\textbf{word} here".into(), "word".into())
        );
        assert_eq!(
            applied("a word here", 4..4, Command::Italic).0,
            "a \\emph{word} here",
            "the word at the cursor"
        );
        let on = "a \\textbf{word} here";
        assert_eq!(
            applied(on, 12..12, Command::Bold),
            ("a word here".into(), String::new())
        );
        let edit = apply(on, 14..14, Command::Bold).unwrap().edit;
        assert_eq!(
            (edit.text.as_str(), edit.selection),
            ("", 15..15),
            "at its end: past it"
        );
        assert_eq!(
            apply("x", 0..1, Command::Strike).unwrap().package,
            Some("ulem")
        );
        assert!(apply("$x$", 1..1, Command::Bold).is_none(), "not in math");
    }

    #[test]
    fn math_and_footnotes() {
        assert_eq!(applied("a b c", 2..3, Command::Math).0, "a $b$ c");
        assert_eq!(applied("a $b$ c", 3..3, Command::Math).0, "a b c");
        assert_eq!(
            applied("a b c", 2..3, Command::DisplayMath).0,
            "a \\[ b \\] c"
        );
        let (out, _) = applied("words", 0..5, Command::Footnote);
        assert_eq!(out, "words\\footnote{}");
    }
}
