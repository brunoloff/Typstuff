//! What is at a position of a text, for the editor: whether it is prose, math, verbatim text or
//! a comment; the command name being typed there; the argument it is in; the environment around
//! it.

use std::ops::Range;

use super::cache::parsed;
use super::node::{Kind, Node};

/// What a position is in.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Mode {
    Prose,
    Math,
    Verbatim,
    Comment,
}

/// The argument a position is in: its command (`\ref`), which of its `{...}` (or `[...]`) it is,
/// from 0, and its inside (bytes).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Argument {
    pub command: String,
    pub index: usize,
    pub optional: bool,
    pub inside: Range<usize>,
}

/// What is at a position (bytes).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Context {
    pub mode: Mode,
    /// The command name the position ends or is inside (`\fo` of `\foo`, or a lone `\`).
    pub command: Option<Range<usize>>,
    pub argument: Option<Argument>,
    /// The innermost environment around it (`itemize`).
    pub environment: Option<String>,
}

/// Commands whose arguments are text in math.
fn is_text_in_math(name: &str) -> bool {
    matches!(
        name,
        "\\text" | "\\mbox" | "\\textrm" | "\\textit" | "\\textbf" | "\\intertext" | "\\emph"
    )
}

pub fn context_at(text: &str, at: usize) -> Context {
    let root = parsed(text);
    let mut path = Vec::new();
    descend(&root, at, &mut path);
    let mut context = Context {
        mode: Mode::Prose,
        command: None,
        argument: None,
        environment: None,
    };
    for (i, node) in path.iter().enumerate() {
        let parent = i.checked_sub(1).map(|p| path[p]);
        step(&mut context, node, parent, text, at);
    }
    context
}

/// What a node on the way down to the position says of it.
fn step(context: &mut Context, node: &Node, parent: Option<&Node>, text: &str, at: usize) {
    match node.kind {
        Kind::InlineMath | Kind::DisplayMath | Kind::MathEnvironment => context.mode = Mode::Math,
        Kind::Verbatim | Kind::Verb => context.mode = Mode::Verbatim,
        Kind::Comment => context.mode = Mode::Comment,
        Kind::ControlWord | Kind::ControlSymbol => context.command = Some(node.range.clone()),
        _ => {}
    }
    if matches!(node.kind, Kind::Environment | Kind::MathEnvironment) {
        context.environment = node.environment_name(text).map(str::to_owned);
    }
    let Some(command) = parent.filter(|p| p.kind == Kind::Command) else {
        return;
    };
    let name = command.command_name(text).unwrap_or("");
    let optional = node.kind == Kind::OptionalArg;
    if !(node.kind == Kind::Group || optional)
        || !node.inside().contains(&at) && node.inside().end != at
    {
        return;
    }
    if node.kind == Kind::Group && is_text_in_math(name) {
        context.mode = Mode::Prose;
    }
    let index = command
        .children
        .iter()
        .filter(|c| c.kind == node.kind)
        .position(|c| std::ptr::eq(c, node))
        .unwrap_or(0);
    context.argument = Some(Argument {
        command: name.to_owned(),
        index,
        optional,
        inside: node.inside(),
    });
}

/// The nodes from the root down to the one the position is in.
pub(super) fn descend<'a>(node: &'a Node, at: usize, path: &mut Vec<&'a Node>) {
    path.push(node);
    if let Some(child) = node.children.iter().find(|c| holds(c, at)) {
        descend(child, at, path);
    }
}

/// Whether a position is in a node: after its start, and before its end (or at it, for a leaf
/// being typed or a node left open).
fn holds(node: &Node, at: usize) -> bool {
    let range = &node.range;
    range.start < at && (at < range.end || (at == range.end && (node.is_leaf() || open(node))))
}

/// Whether a node ends left open: it, or its last child, has no closer, or ends in a command's
/// name (still being typed).
fn open(node: &Node) -> bool {
    node.unclosed
        || matches!(node.kind, Kind::ControlWord | Kind::ControlSymbol)
        || node.children.last().is_some_and(open)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn at(text: &str, needle: &str) -> usize {
        text.find(needle).unwrap() + needle.len()
    }

    #[test]
    fn modes() {
        let text = "a $x \\text{b}$ % c\n\\begin{verbatim}v\\end{verbatim}";
        assert_eq!(context_at(text, 1).mode, Mode::Prose);
        assert_eq!(context_at(text, at(text, "$x")).mode, Mode::Math);
        assert_eq!(
            context_at(text, at(text, "{b")).mode,
            Mode::Prose,
            "text in math"
        );
        assert_eq!(context_at(text, at(text, "% c")).mode, Mode::Comment);
        assert_eq!(context_at(text, at(text, "}v")).mode, Mode::Verbatim);
    }

    #[test]
    fn a_command_being_typed_and_an_argument() {
        let text = "See \\re and \\ref{fig:a,fi} \\begin{ite";
        let typed = context_at(text, at(text, "\\re")).command.unwrap();
        assert_eq!(&text[typed], "\\re");
        let lone = "x \\";
        assert_eq!(context_at(lone, lone.len()).command, Some(2..3));
        let reference = context_at(text, at(text, ",fi")).argument.unwrap();
        assert_eq!((reference.command.as_str(), reference.index), ("\\ref", 0));
        assert_eq!(&text[reference.inside], "fig:a,fi");
        let begin = context_at(text, text.len()).argument.unwrap();
        assert_eq!(begin.command, "\\begin");
        assert_eq!(
            context_at(text, at(text, "\\ref{")).command,
            None,
            "past the name"
        );
    }

    #[test]
    fn the_environment_around() {
        let text = "\\begin{itemize}\n\\item a\n\\end{itemize}";
        let inside = context_at(text, at(text, "item a"));
        assert_eq!(inside.environment.as_deref(), Some("itemize"));
        assert_eq!(context_at(text, 0).environment, None);
    }
}
