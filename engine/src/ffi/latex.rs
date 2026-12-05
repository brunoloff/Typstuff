//! LaTeX's syntax for the editor (crate::latex_syntax), as JSON with UTF-16 positions.

use std::ffi::c_char;

use serde_json::{Value, json};

use super::inspect::into_c;
use super::{c_string, catch, text_arg};
use crate::latex_syntax::labels::label_uses;
use crate::latex_syntax::language::document_language;
use crate::latex_syntax::outline::{Entry, EntryKind, outline};
use crate::latex_syntax::prose::prose;
use crate::latex_syntax::utf16::Utf16;

/// UTF-16 positions and line numbers of one text.
pub(super) struct Places<'a> {
    utf16: Utf16,
    text: &'a str,
}

impl<'a> Places<'a> {
    pub(super) fn new(text: &'a str) -> Self {
        Self {
            utf16: Utf16::new(text),
            text,
        }
    }

    pub(super) fn unit(&self, byte: usize) -> usize {
        self.utf16.at(byte)
    }

    /// The UTF-16 start of the line a byte is on, and its number from 1.
    fn line(&self, byte: usize) -> (usize, usize) {
        let before = &self.text[..byte];
        let start = before.rfind('\n').map_or(0, |i| i + 1);
        (self.unit(start), before.matches('\n').count() + 1)
    }
}

fn entry_json(entry: &Entry, places: &Places) -> Value {
    let kind = match entry.kind {
        EntryKind::Heading => "heading",
        EntryKind::Figure => "figure",
        EntryKind::Label => "label",
        EntryKind::Include => "include",
    };
    let (position, line) = places.line(entry.start);
    json!({"kind": kind, "position": position, "line": line, "level": entry.level,
           "text": entry.text, "slide": entry.slide, "detail": entry.detail})
}

/// # Safety
/// `utf8` is null (with len 0) or points to len readable bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_outline(utf8: *const c_char, len: usize) -> *mut c_char {
    into_c(catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(utf8, len) }?;
        let places = Places::new(text);
        Ok(outline(text)
            .iter()
            .map(|e| entry_json(e, &places))
            .collect())
    }))
}

/// # Safety
/// `utf8` is null (with len 0) or points to len readable bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_labels(utf8: *const c_char, len: usize) -> *mut c_char {
    into_c(catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(utf8, len) }?;
        let places = Places::new(text);
        Ok(label_uses(text)
            .iter()
            .map(|u| {
                json!({"name": &text[u.name.clone()], "start": places.unit(u.name.start),
                       "end": places.unit(u.name.end), "command": places.unit(u.command.start),
                       "definition": u.definition})
            })
            .collect())
    }))
}

/// # Safety
/// `utf8` is null (with len 0) or points to len readable bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_prose(utf8: *const c_char, len: usize) -> *mut c_char {
    into_c(catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(utf8, len) }?;
        Ok(json!(prose(text)))
    }))
}

/// # Safety
/// `utf8` is null (with len 0) or points to len readable bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_language(utf8: *const c_char, len: usize) -> *mut c_char {
    let found = catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(utf8, len) }?;
        Ok(document_language(text))
    });
    match found {
        Ok(Some(code)) => c_string(&code).into_raw(),
        _ => std::ptr::null_mut(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn places_are_utf16_and_lines_from_one() {
        let places = Places::new("ü\n😀 x\ny");
        assert_eq!(places.unit(0), 0);
        assert_eq!(places.unit(3), 2);
        assert_eq!(places.line(3), (2, 2)); // the 😀 line starts at unit 2
        assert_eq!(places.line(places.text.len()), (7, 3));
    }
}
