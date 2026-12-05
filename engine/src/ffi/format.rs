//! The toolbar's formatting: styles at a place, and the edits of its commands.

use std::ffi::{CString, c_char, c_int};

use typst::syntax::Lines;

use super::{c_string, catch, free, into_raw, query, status, text_arg, write_out};
use crate::error::{Error, Result};
use crate::format::{self, Command, Edit, Mode, Styles};
use crate::latex_syntax::format as latex_format;

/// PtStyles.
#[repr(C)]
#[derive(Default)]
pub struct PtStyles {
    pub mode: c_int,
    pub bold: c_int,
    pub italic: c_int,
    pub underline: c_int,
    pub strike: c_int,
    pub highlight: c_int,
    pub code: c_int,
    pub superscript: c_int,
    pub subscript: c_int,
    pub math: c_int,
    pub display_math: c_int,
    pub link: c_int,
    pub footnote: c_int,
    pub quote: c_int,
    pub heading: c_int,
    pub list: c_int,
}

/// PtEdit: an edit of a command, in UTF-16 positions.
pub struct PtEdit {
    start: usize,
    end: usize,
    text: CString,
    selection_start: usize,
    selection_end: usize,
    /// The package the edit needs loaded (LaTeX's `\sout`: "ulem"), if any.
    package: Option<CString>,
}

fn utf16(lines: &Lines<String>, byte: usize) -> Result<usize> {
    lines
        .byte_to_utf16(byte)
        .ok_or_else(|| Error::argument("position outside the text"))
}

fn byte(lines: &Lines<String>, position: usize) -> Result<usize> {
    lines
        .utf16_to_byte(position)
        .ok_or_else(|| Error::argument("position outside the text"))
}

fn command(code: c_int, level: c_int) -> Option<Command> {
    Some(match code {
        0 => Command::Bold,
        1 => Command::Italic,
        2 => Command::Underline,
        3 => Command::Strike,
        4 => Command::Highlight,
        5 => Command::Code,
        6 => Command::Superscript,
        7 => Command::Subscript,
        8 => Command::Math,
        9 => Command::DisplayMath,
        10 => Command::Link,
        11 => Command::Footnote,
        12 => Command::Paragraph,
        13 => Command::Heading(u8::try_from(level).ok().filter(|l| (1..=6).contains(l))?),
        14 => Command::Bullet,
        15 => Command::Numbered,
        16 => Command::Quote,
        _ => return None,
    })
}

/// Styles as the C interface gives them.
fn styles_struct(s: &Styles) -> PtStyles {
    let flag = c_int::from;
    PtStyles {
        mode: match s.mode {
            Mode::Markup => 0,
            Mode::Math => 1,
            Mode::Code => 2,
            Mode::Raw => 3,
        },
        bold: flag(s.bold),
        italic: flag(s.italic),
        underline: flag(s.underline),
        strike: flag(s.strike),
        highlight: flag(s.highlight),
        code: flag(s.code),
        superscript: flag(s.superscript),
        subscript: flag(s.subscript),
        math: flag(s.math),
        display_math: flag(s.display_math),
        link: flag(s.link),
        footnote: flag(s.footnote),
        quote: flag(s.quote),
        heading: c_int::try_from(s.heading).unwrap_or(0),
        list: c_int::from(s.list),
    }
}

/// An edit of `text` in UTF-16 positions, with the package it needs.
fn edit_struct(
    text: &str,
    lines: &Lines<String>,
    edit: &Edit,
    package: Option<&str>,
) -> Result<PtEdit> {
    let mut after = text.to_string();
    after.replace_range(edit.range.clone(), &edit.text);
    let after = Lines::new(after);
    Ok(PtEdit {
        start: utf16(lines, edit.range.start)?,
        end: utf16(lines, edit.range.end)?,
        text: c_string(&edit.text),
        selection_start: utf16(&after, edit.selection.start)?,
        selection_end: utf16(&after, edit.selection.end)?,
        package: package.map(c_string),
    })
}

/// # Safety
/// `text` points to `len` bytes of UTF-8; `out` is valid for writes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_format_styles(
    text: *const c_char,
    len: usize,
    position: usize,
    out: *mut PtStyles,
) -> c_int {
    status(catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(text, len) }?;
        let lines = Lines::new(text.to_string());
        let styles = styles_struct(&format::styles_at(text, byte(&lines, position)?));
        unsafe { write_out(out, styles, "out") }
    }))
}

/// # Safety
/// `text` points to `len` bytes of UTF-8.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_format_apply(
    text: *const c_char,
    len: usize,
    start: usize,
    end: usize,
    code: c_int,
    level: c_int,
) -> *mut PtEdit {
    into_raw(catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(text, len) }?;
        let Some(command) = command(code, level) else {
            return Err(Error::argument("no such formatting command"));
        };
        let lines = Lines::new(text.to_string());
        let (from, to) = (byte(&lines, start.min(end))?, byte(&lines, start.max(end))?);
        let Some(edit) = format::apply(text, from..to, command) else {
            return Ok(None);
        };
        edit_struct(text, &lines, &edit, None).map(Some)
    }))
}

/// LaTeX's styles at a place (crate::latex_syntax::format), as pt_format_styles gives Typst's.
///
/// # Safety
/// `text` is null (with len 0) or points to len readable bytes; `out` is valid.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_format_styles(
    text: *const c_char,
    len: usize,
    position: usize,
    out: *mut PtStyles,
) -> c_int {
    status(catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(text, len) }?;
        let lines = Lines::new(text.to_string());
        let styles = styles_struct(&latex_format::styles_at(text, byte(&lines, position)?));
        // SAFETY: the caller promises a valid out pointer.
        unsafe { write_out(out, styles, "out") }
    }))
}

/// LaTeX's edit of a format command, as pt_format_apply gives Typst's (pt_edit_package says
/// the package it needs).
///
/// # Safety
/// `text` is null (with len 0) or points to len readable bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_format_apply(
    text: *const c_char,
    len: usize,
    start: usize,
    end: usize,
    code: c_int,
    level: c_int,
) -> *mut PtEdit {
    into_raw(catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(text, len) }?;
        let Some(command) = command(code, level) else {
            return Err(Error::argument("no such formatting command"));
        };
        let lines = Lines::new(text.to_string());
        let (from, to) = (byte(&lines, start.min(end))?, byte(&lines, start.max(end))?);
        let Some(found) = latex_format::apply(text, from..to, command) else {
            return Ok(None);
        };
        edit_struct(text, &lines, &found.edit, found.package).map(Some)
    }))
}

/// The package an edit needs loaded ("ulem"), owned by the edit; null for none.
///
/// # Safety
/// `edit` is null or a live edit.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_edit_package(edit: *const PtEdit) -> *const c_char {
    // SAFETY: passed on from the caller.
    unsafe {
        query(edit, std::ptr::null(), |edit| {
            Some(
                edit.package
                    .as_ref()
                    .map_or(std::ptr::null(), |p| p.as_ptr()),
            )
        })
    }
}

/// # Safety
/// `edit` is null or came from `pt_format_apply` and was not freed yet.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_edit_free(edit: *mut PtEdit) {
    // SAFETY: passed on from the caller.
    unsafe { free(edit) }
}

/// # Safety
/// `edit` is null or a live edit.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_edit_range(
    edit: *const PtEdit,
    start: *mut usize,
    end: *mut usize,
) -> c_int {
    // SAFETY: passed on from the caller.
    let Some(edit) = (unsafe { edit.as_ref() }) else {
        return status(Err(Error::argument("edit is null")));
    };
    // SAFETY: the caller promises valid out pointers.
    status(unsafe {
        write_out(start, edit.start, "start").and_then(|()| write_out(end, edit.end, "end"))
    })
}

/// # Safety
/// `edit` is null or a live edit.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_edit_selection(
    edit: *const PtEdit,
    start: *mut usize,
    end: *mut usize,
) -> c_int {
    // SAFETY: passed on from the caller.
    let Some(edit) = (unsafe { edit.as_ref() }) else {
        return status(Err(Error::argument("edit is null")));
    };
    // SAFETY: the caller promises valid out pointers.
    status(unsafe {
        write_out(start, edit.selection_start, "start")
            .and_then(|()| write_out(end, edit.selection_end, "end"))
    })
}

/// # Safety
/// `edit` is null or a live edit.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_edit_text(edit: *const PtEdit) -> *const c_char {
    // SAFETY: passed on from the caller.
    unsafe { query(edit, std::ptr::null(), |edit| Some(edit.text.as_ptr())) }
}
