//! Parsing: tokens into the tree, by recursive descent. An approximation of what TeX does, as
//! editors read LaTeX: a command takes the `*`, `[...]` and `{...}` right after it.

use super::commands::{is_math_environment, is_verb_command, is_verbatim_environment};
use super::lexer::Lexer;
use super::node::{Kind, Node};

/// What ends a run of content.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Stop {
    End,
    Brace,
    Bracket,
    Dollar,
    DoubleDollar,
    /// `\)`.
    Paren,
    /// `\]`.
    MathBracket,
    /// `\end`.
    Environment,
}

/// Commands that take a delimiter, not an optional argument, after them: `\left[`.
fn takes_delimiter(name: &str) -> bool {
    matches!(
        name,
        "\\left"
            | "\\right"
            | "\\middle"
            | "\\big"
            | "\\Big"
            | "\\bigg"
            | "\\Bigg"
            | "\\bigl"
            | "\\bigr"
            | "\\Bigl"
            | "\\Bigr"
            | "\\biggl"
            | "\\biggr"
            | "\\Biggl"
            | "\\Biggr"
    )
}

/// Parses a whole text. `@` is a letter in a package's or a class's text from the start.
pub fn parse(text: &str) -> Node {
    let package = ["\\ProvidesPackage", "\\ProvidesClass", "\\NeedsTeXFormat"]
        .iter()
        .any(|marker| text.contains(marker));
    let mut parser = Parser {
        lexer: Lexer::new(text, package),
    };
    let children = parser.content(Stop::End);
    let mut root = Node::inner(Kind::Root, children, 0);
    root.range = 0..text.len();
    root
}

struct Parser<'a> {
    lexer: Lexer<'a>,
}

impl Parser<'_> {
    fn content(&mut self, stop: Stop) -> Vec<Node> {
        let mut out = Vec::new();
        while let Some(token) = self.lexer.peek() {
            if self.stops(&token, stop) || self.paragraph_ends_math(&token, stop) {
                break;
            }
            out.push(self.item(token));
        }
        out
    }

    fn stops(&self, token: &Node, stop: Stop) -> bool {
        let text = token.text(self.lexer.text());
        match stop {
            Stop::End => false,
            Stop::Brace => token.kind == Kind::RBrace,
            Stop::Bracket => token.kind == Kind::RBracket,
            Stop::Dollar => token.kind == Kind::Dollar,
            Stop::DoubleDollar => token.kind == Kind::DoubleDollar,
            Stop::Paren => text == "\\)",
            Stop::MathBracket => text == "\\]",
            Stop::Environment => text == "\\end",
        }
    }

    /// Inline math left open ends at a blank line, as TeX's does, rather than at the text's end.
    fn paragraph_ends_math(&self, token: &Node, stop: Stop) -> bool {
        if !matches!(stop, Stop::Dollar | Stop::Paren) || token.kind != Kind::Newline {
            return false;
        }
        let rest = &self.lexer.text()[token.range.end..];
        rest.trim_start_matches([' ', '\t'])
            .starts_with(['\n', '\r'])
    }

    fn item(&mut self, token: Node) -> Node {
        let text = token.text(self.lexer.text());
        match token.kind {
            Kind::LBrace => self.delimited(Kind::Group, Stop::Brace),
            Kind::Dollar => self.delimited(Kind::InlineMath, Stop::Dollar),
            Kind::DoubleDollar => self.delimited(Kind::DisplayMath, Stop::DoubleDollar),
            Kind::ControlSymbol if text == "\\(" => self.delimited(Kind::InlineMath, Stop::Paren),
            Kind::ControlSymbol if text == "\\[" => {
                self.delimited(Kind::DisplayMath, Stop::MathBracket)
            }
            Kind::ControlSymbol if text == "\\\\" => self.command(),
            Kind::ControlWord => self.command(),
            _ => self.lexer.next().expect("peeked"),
        }
    }

    /// An opener, the content up to its closer, and the closer (when it comes).
    fn delimited(&mut self, kind: Kind, stop: Stop) -> Node {
        let at = self.lexer.position;
        let mut children = vec![self.lexer.next().expect("peeked")];
        children.extend(self.content(stop));
        let closed = self.lexer.peek().is_some_and(|t| self.stops(&t, stop));
        if closed {
            children.push(self.lexer.next().expect("peeked"));
        }
        let mut node = Node::inner(kind, children, at);
        node.unclosed = !closed;
        node
    }

    fn command(&mut self) -> Node {
        let name_token = self.lexer.peek().expect("peeked");
        let name = name_token.text(self.lexer.text());
        if name == "\\begin" {
            return self.environment();
        }
        if is_verb_command(name) {
            return self.verb();
        }
        match name {
            "\\makeatletter" => self.lexer.at_letter = true,
            "\\makeatother" => self.lexer.at_letter = false,
            _ => {}
        }
        let at = self.lexer.position;
        let mut children = vec![self.lexer.next().expect("peeked")];
        if self.lexer.current_char() == Some('*') {
            children.push(self.lexer.take_until(Kind::Star, self.lexer.position + 1));
        }
        let groups = if name == "\\end" { 1 } else { usize::MAX };
        if !takes_delimiter(name) {
            self.arguments(&mut children, groups);
        }
        Node::inner(Kind::Command, children, at)
    }

    /// The `[...]` and `{...}` right after a command (at most `groups` of the latter).
    fn arguments(&mut self, children: &mut Vec<Node>, groups: usize) {
        let mut taken = 0;
        while taken < groups {
            match self.lexer.current_char() {
                Some('{') => {
                    children.push(self.delimited(Kind::Group, Stop::Brace));
                    taken += 1;
                }
                Some('[') if groups == usize::MAX => {
                    children.push(self.delimited(Kind::OptionalArg, Stop::Bracket));
                }
                _ => break,
            }
        }
    }

    /// `\begin{name}`, its body, and its `\end{name}`.
    fn environment(&mut self) -> Node {
        let at = self.lexer.position;
        let mut begin = vec![self.lexer.next().expect("peeked")];
        self.arguments(&mut begin, usize::MAX);
        let begin = Node::inner(Kind::Command, begin, at);
        let source = self.lexer.text();
        let name = begin
            .groups()
            .next()
            .map(|g| source[g.inside()].trim())
            .unwrap_or("");
        let kind = if is_math_environment(name) {
            Kind::MathEnvironment
        } else {
            Kind::Environment
        };
        let mut children = vec![begin];
        if is_verbatim_environment(name) {
            let end = source[self.lexer.position..]
                .find(&format!("\\end{{{name}}}"))
                .map_or(source.len(), |i| self.lexer.position + i);
            children.push(self.lexer.take_until(Kind::Verbatim, end));
        } else {
            children.extend(self.content(Stop::Environment));
        }
        let closed = self.lexer.peek().is_some_and(|t| t.text(source) == "\\end");
        if closed {
            children.push(self.command());
        }
        children.retain(|c| !c.range.is_empty() || c.kind != Kind::Verbatim);
        let mut node = Node::inner(kind, children, at);
        node.unclosed = !closed;
        node
    }

    /// `\verb|...|` and its kin, as one leaf: up to the delimiter's next one on the line (to
    /// `}` after a `{`), or the line's end when it never comes.
    fn verb(&mut self) -> Node {
        let source = self.lexer.text();
        let start = self.lexer.position;
        let name = self.lexer.next().expect("peeked");
        let mut at = name.range.end;
        if source[at..].starts_with('*') {
            at += 1;
        }
        if name.text(source) == "\\mintinline" && source[at..].starts_with('{') {
            at += source[at..].find('}').map_or(source.len() - at, |i| i + 1);
        }
        let end = verb_end(source, at);
        self.lexer.position = start;
        self.lexer.take_until(Kind::Verb, end)
    }
}

/// Where a verbatim argument starting at `at` (its delimiter) ends.
fn verb_end(source: &str, at: usize) -> usize {
    let Some(delimiter) = source[at..].chars().next().filter(|c| *c != '\n') else {
        return at;
    };
    let closer = if delimiter == '{' { '}' } else { delimiter };
    let body = at + delimiter.len_utf8();
    let line_end = source[body..].find('\n').map_or(source.len(), |i| body + i);
    source[body..line_end]
        .find(closer)
        .map_or(line_end, |i| body + i + closer.len_utf8())
}
