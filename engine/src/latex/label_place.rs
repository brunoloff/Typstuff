//! Where a label's element starts, for a link to the label (`\hyperref[name]{…}`'s Go to): the
//! environment its `\label` is in (a figure, an equation), else the heading before it, else the
//! `\label` itself.

use super::compiled::Compiled;
use crate::latex_syntax::around::around;
use crate::latex_syntax::labels::label_uses;
use crate::latex_syntax::outline::{EntryKind, outline};
use crate::latex_syntax::utf16::Utf16;

impl Compiled {
    /// The project file and UTF-16 position the label `name` marks, its files in path order.
    pub fn label_place(&self, name: &str) -> Option<(String, usize)> {
        let mut paths: Vec<&String> = self.texts.keys().filter(|p| p.ends_with(".tex")).collect();
        paths.sort();
        for path in paths {
            let text = &self.texts[path];
            let Some(found) = label_uses(text)
                .into_iter()
                .find(|u| u.definition && &text[u.name.clone()] == name)
            else {
                continue;
            };
            let at = found.command.start;
            let start = around(text, at)
                .labelled
                .map(|l| l.range.start)
                .or_else(|| heading_before(text, at))
                .unwrap_or(at);
            return Some((path.clone(), Utf16::new(text).at(start)));
        }
        None
    }
}

/// Where the last heading before a byte starts.
fn heading_before(text: &str, at: usize) -> Option<usize> {
    outline(text)
        .into_iter()
        .filter(|e| e.kind == EntryKind::Heading && e.start <= at)
        .map(|e| e.start)
        .last()
}
