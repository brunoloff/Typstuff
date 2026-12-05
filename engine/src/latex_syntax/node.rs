//! The syntax tree's nodes: byte ranges of the text, each leaf a token, so that the leaves in
//! order are the whole text again.

use std::ops::Range;

/// What a node is.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Kind {
    // Leaves.
    /// `\name` (letters; `@` too after `\makeatletter`).
    ControlWord,
    /// `\` and one other character: `\\`, `\%`, `\{`, `\(`, `\,`.
    ControlSymbol,
    /// A starred command's `*`.
    Star,
    Text,
    Space,
    Newline,
    /// From `%` to the line's end.
    Comment,
    LBrace,
    RBrace,
    LBracket,
    RBracket,
    Dollar,
    DoubleDollar,
    Ampersand,
    Tilde,
    Caret,
    Underscore,
    /// `#1` in a definition.
    Parameter,
    /// A verbatim environment's body, as it is.
    Verbatim,
    /// `\verb|...|`, `\lstinline|...|`: all of it.
    Verb,
    // Inner nodes.
    Root,
    /// A control word with its star and the arguments right after it.
    Command,
    /// `{...}`.
    Group,
    /// `[...]` after a command.
    OptionalArg,
    /// `\begin{name}...\end{name}`.
    Environment,
    /// An environment of math: equation, align, gather and the rest.
    MathEnvironment,
    /// `$...$` and `\(...\)`.
    InlineMath,
    /// `$$...$$` and `\[...\]`.
    DisplayMath,
}

/// A node: its kind, its byte range, its children in order (none for a leaf), and whether it
/// was left open at the text's end (a group, math or an environment without its closer).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Node {
    pub kind: Kind,
    pub range: Range<usize>,
    pub children: Vec<Node>,
    pub unclosed: bool,
}

impl Node {
    pub fn leaf(kind: Kind, range: Range<usize>) -> Self {
        Self {
            kind,
            range,
            children: Vec::new(),
            unclosed: false,
        }
    }

    /// An inner node over its children (empty at `at` when it has none).
    pub fn inner(kind: Kind, children: Vec<Node>, at: usize) -> Self {
        let start = children.first().map_or(at, |c| c.range.start);
        let end = children.last().map_or(at, |c| c.range.end);
        Self {
            kind,
            range: start..end,
            children,
            unclosed: false,
        }
    }

    pub fn is_leaf(&self) -> bool {
        self.children.is_empty() && !matches!(self.kind, Kind::Root)
    }

    pub fn text<'a>(&self, source: &'a str) -> &'a str {
        &source[self.range.clone()]
    }

    /// A command's name with its backslash: `\section`, `\\`.
    pub fn command_name<'a>(&self, source: &'a str) -> Option<&'a str> {
        let first = self.children.first()?;
        (self.kind == Kind::Command).then(|| first.text(source))
    }

    pub fn is_starred(&self) -> bool {
        self.kind == Kind::Command && self.children.get(1).is_some_and(|c| c.kind == Kind::Star)
    }

    /// A command's `{...}` arguments, in order.
    pub fn groups(&self) -> impl Iterator<Item = &Node> {
        self.children.iter().filter(|c| c.kind == Kind::Group)
    }

    /// A group's or argument's inside, without its delimiters.
    pub fn inside(&self) -> Range<usize> {
        let opened = self
            .children
            .first()
            .map_or(self.range.start, |c| c.range.end);
        let closed = if self.unclosed {
            self.range.end
        } else {
            self.children
                .last()
                .map_or(self.range.end, |c| c.range.start)
        };
        opened..closed.max(opened)
    }

    /// The children between a group's or argument's delimiters.
    pub fn inner_children(&self) -> &[Node] {
        let count = self.children.len();
        if count == 0 {
            return &[];
        }
        let end = if self.unclosed { count } else { count - 1 };
        &self.children[1..end.max(1)]
    }

    /// An environment's name, from its `\begin{name}`.
    pub fn environment_name<'a>(&self, source: &'a str) -> Option<&'a str> {
        if !matches!(self.kind, Kind::Environment | Kind::MathEnvironment) {
            return None;
        }
        let begin = self.children.first()?;
        Some(source[begin.groups().next()?.inside()].trim())
    }

    /// The leaves under this node, in order.
    pub fn leaves(&self) -> Vec<&Node> {
        let mut out = Vec::new();
        self.collect_leaves(&mut out);
        out
    }

    fn collect_leaves<'a>(&'a self, out: &mut Vec<&'a Node>) {
        if self.is_leaf() {
            out.push(self);
        }
        for child in &self.children {
            child.collect_leaves(out);
        }
    }
}
