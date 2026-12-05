//! LaTeX's tokens, read one at a time from a position, so that the parser can change what a
//! letter is (`@` is one after `\makeatletter`) as it goes.

use std::ops::Range;

use super::node::{Kind, Node};

/// Reads tokens of a text from `position` on.
pub struct Lexer<'a> {
    text: &'a str,
    pub position: usize,
    /// Whether `@` is a letter in control words (`\makeatletter`, packages and classes).
    pub at_letter: bool,
}

impl<'a> Lexer<'a> {
    pub fn new(text: &'a str, at_letter: bool) -> Self {
        Self {
            text,
            position: 0,
            at_letter,
        }
    }

    pub fn text(&self) -> &'a str {
        self.text
    }

    /// The character at the position, if any.
    pub fn current_char(&self) -> Option<char> {
        self.text[self.position..].chars().next()
    }

    /// The next token, without reading it.
    pub fn peek(&self) -> Option<Node> {
        let rest = &self.text[self.position..];
        let first = rest.chars().next()?;
        let (kind, len) = self.token(rest, first);
        Some(Node::leaf(kind, self.position..self.position + len))
    }

    /// Reads the next token.
    pub fn next(&mut self) -> Option<Node> {
        let token = self.peek()?;
        self.position = token.range.end;
        Some(token)
    }

    /// Reads the text up to `end` (a byte position) as one leaf.
    pub fn take_until(&mut self, kind: Kind, end: usize) -> Node {
        let range: Range<usize> = self.position..end.min(self.text.len()).max(self.position);
        self.position = range.end;
        Node::leaf(kind, range)
    }

    fn token(&self, rest: &str, first: char) -> (Kind, usize) {
        match first {
            '\\' => self.control(rest),
            '%' => (Kind::Comment, rest.find(['\n', '\r']).unwrap_or(rest.len())),
            '\n' => (Kind::Newline, 1),
            '\r' => (Kind::Newline, if rest.starts_with("\r\n") { 2 } else { 1 }),
            ' ' | '\t' => (
                Kind::Space,
                rest.len() - rest.trim_start_matches([' ', '\t']).len(),
            ),
            '{' => (Kind::LBrace, 1),
            '}' => (Kind::RBrace, 1),
            '[' => (Kind::LBracket, 1),
            ']' => (Kind::RBracket, 1),
            '$' if rest.starts_with("$$") => (Kind::DoubleDollar, 2),
            '$' => (Kind::Dollar, 1),
            '&' => (Kind::Ampersand, 1),
            '~' => (Kind::Tilde, 1),
            '^' => (Kind::Caret, 1),
            '_' => (Kind::Underscore, 1),
            '#' => (
                Kind::Parameter,
                1 + rest[1..]
                    .chars()
                    .next()
                    .filter(char::is_ascii_digit)
                    .map_or(0, |_| 1),
            ),
            _ => (Kind::Text, text_length(rest)),
        }
    }

    /// `\name`, or `\` and the one character after it.
    fn control(&self, rest: &str) -> (Kind, usize) {
        let letters = rest[1..]
            .char_indices()
            .find(|&(_, c)| !(c.is_ascii_alphabetic() || (self.at_letter && c == '@')))
            .map_or(rest.len() - 1, |(i, _)| i);
        if letters > 0 {
            return (Kind::ControlWord, 1 + letters);
        }
        let symbol = rest[1..].chars().next().map_or(0, char::len_utf8);
        (Kind::ControlSymbol, 1 + symbol)
    }
}

/// The length of a run of plain text: up to the next character that means something.
fn text_length(rest: &str) -> usize {
    rest.char_indices()
        .find(|&(i, c)| i > 0 && is_special(c))
        .map_or(rest.len(), |(i, _)| i)
}

fn is_special(c: char) -> bool {
    matches!(
        c,
        '\\' | '%'
            | '\n'
            | '\r'
            | ' '
            | '\t'
            | '{'
            | '}'
            | '['
            | ']'
            | '$'
            | '&'
            | '~'
            | '^'
            | '_'
            | '#'
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    fn kinds(text: &str, at_letter: bool) -> Vec<(Kind, &str)> {
        let mut lexer = Lexer::new(text, at_letter);
        let mut out = Vec::new();
        while let Some(token) = lexer.next() {
            out.push((token.kind, &text[token.range]));
        }
        out
    }

    #[test]
    fn reads_control_words_and_symbols() {
        assert_eq!(
            kinds("\\section*{A}\\\\ \\%", false),
            vec![
                (Kind::ControlWord, "\\section"),
                (Kind::Text, "*"),
                (Kind::LBrace, "{"),
                (Kind::Text, "A"),
                (Kind::RBrace, "}"),
                (Kind::ControlSymbol, "\\\\"),
                (Kind::Space, " "),
                (Kind::ControlSymbol, "\\%"),
            ]
        );
    }

    #[test]
    fn at_is_a_letter_only_when_said() {
        assert_eq!(kinds("\\a@b", false)[0], (Kind::ControlWord, "\\a"));
        assert_eq!(kinds("\\a@b", true), vec![(Kind::ControlWord, "\\a@b")]);
    }

    #[test]
    fn reads_comments_math_and_parameters() {
        assert_eq!(
            kinds("a%c\n$$x^#1", false),
            vec![
                (Kind::Text, "a"),
                (Kind::Comment, "%c"),
                (Kind::Newline, "\n"),
                (Kind::DoubleDollar, "$$"),
                (Kind::Text, "x"),
                (Kind::Caret, "^"),
                (Kind::Parameter, "#1"),
            ]
        );
    }

    #[test]
    fn a_backslash_at_the_end_and_unicode_text() {
        assert_eq!(
            kinds("ü\\", false),
            vec![(Kind::Text, "ü"), (Kind::ControlSymbol, "\\")]
        );
        assert_eq!(kinds("\\ü", false), vec![(Kind::ControlSymbol, "\\ü")]);
    }
}
