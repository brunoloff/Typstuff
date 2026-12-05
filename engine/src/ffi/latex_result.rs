//! LaTeX's builds (the `latex` feature): crate::latex::Compiled for C.

use std::collections::HashMap;
use std::ffi::{CString, c_char, c_int};
use std::sync::{Mutex, PoisonError};

use super::image::PtImage;
use super::places::PtArea;
use super::result::PtCaret;
use super::{c_string, catch, free, into_raw, query, str_arg, write_out};
use crate::error::{Error, Result};
use crate::latex::Compiled;

/// PtLatexResult: a build, its diagnostics' strings kept for C.
pub struct PtLatexResult {
    pub(super) built: Compiled,
    strings: Vec<[CString; 3]>,
    /// Project paths as C strings, made as position_at names them.
    paths: Mutex<HashMap<String, CString>>,
}

fn code(result: Result<()>) -> c_int {
    super::status(result)
}

impl PtLatexResult {
    /// A project path as a C string the result keeps (valid until it is freed).
    fn path_string(&self, path: &str) -> *const c_char {
        let mut paths = self.paths.lock().unwrap_or_else(PoisonError::into_inner);
        paths
            .entry(path.to_owned())
            .or_insert_with(|| c_string(path))
            .as_ptr()
    }

    pub(super) fn new(built: Compiled) -> Self {
        let strings = built
            .diagnostics
            .iter()
            .map(|d| [c_string(&d.message), c_string(&d.hints), c_string(&d.path)])
            .collect();
        Self {
            built,
            strings,
            paths: Mutex::default(),
        }
    }
}

/// # Safety
/// `result` is null or live, not used afterwards.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_free(result: *mut PtLatexResult) {
    // SAFETY: passed on from the caller.
    unsafe { free(result) }
}

/// # Safety
/// `result` is null or live.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_page_count(result: *const PtLatexResult) -> usize {
    // SAFETY: passed on from the caller.
    unsafe { query(result, 0, |r| Some(r.built.pages.len())) }
}

/// The page's width, height (points) and hash through the out pointers; PT_ERR_ARGUMENT for no
/// such page.
///
/// # Safety
/// `result` is null or live; the out pointers are valid for writes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_page(
    result: *const PtLatexResult,
    page: usize,
    width: *mut f64,
    height: *mut f64,
    hash: *mut u64,
) -> c_int {
    // SAFETY: passed on from the caller.
    let Some(found) = (unsafe { query(result, None, |r| Some(r.built.pages.get(page).copied())) })
    else {
        return code(Err(Error::argument("no such page")));
    };
    // SAFETY: passed on from the caller.
    code(unsafe {
        write_out(width, found.width, "width")
            .and_then(|()| write_out(height, found.height, "height"))
            .and_then(|()| write_out(hash, found.hash, "hash"))
    })
}

/// # Safety
/// `result` is null or live.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_render_page(
    result: *const PtLatexResult,
    page: usize,
    pixels_per_point: f32,
) -> *mut PtImage {
    // SAFETY: the caller promises the pointer is null or valid.
    let Some(result) = (unsafe { result.as_ref() }) else {
        return std::ptr::null_mut();
    };
    into_raw(catch(|| {
        Ok(result.built.render(page, pixels_per_point).map(PtImage))
    }))
}

/// # Safety
/// `result` is null or live; the out pointers are valid for writes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_pdf(
    result: *const PtLatexResult,
    data: *mut *const u8,
    len: *mut usize,
) -> c_int {
    // SAFETY: passed on from the caller.
    let Some(pdf) = (unsafe { result.as_ref() }).map(|r| &r.built.pdf) else {
        return code(Err(Error::argument("result is null")));
    };
    if pdf.is_empty() {
        return code(Err(Error::not_found("the build made no PDF")));
    }
    // SAFETY: passed on from the caller.
    code(unsafe {
        write_out(data, pdf.as_ptr(), "data").and_then(|()| write_out(len, pdf.len(), "len"))
    })
}

/// # Safety
/// `result` is null or live.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_diagnostic_count(result: *const PtLatexResult) -> usize {
    // SAFETY: passed on from the caller.
    unsafe { query(result, 0, |r| Some(r.built.diagnostics.len())) }
}

/// A diagnostic: whether it is an error, its UTF-16 range, and its message, hints and path
/// (strings owned by the result).
///
/// # Safety
/// `result` is null or live; the out pointers are valid for writes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_diagnostic(
    result: *const PtLatexResult,
    index: usize,
    error: *mut c_int,
    start: *mut usize,
    end: *mut usize,
    strings: *mut *const c_char,
) -> c_int {
    // SAFETY: the caller promises the pointer is null or valid.
    let Some(result) = (unsafe { result.as_ref() }) else {
        return code(Err(Error::argument("result is null")));
    };
    let (Some(d), Some(s)) = (
        result.built.diagnostics.get(index),
        result.strings.get(index),
    ) else {
        return code(Err(Error::argument("no such diagnostic")));
    };
    // SAFETY: the caller promises `strings` is valid for three writes.
    code(unsafe {
        write_out(error, c_int::from(d.error), "error")
            .and_then(|()| write_out(start, d.start, "start"))
            .and_then(|()| write_out(end, d.end, "end"))
            .and_then(|()| write_out(strings, s[0].as_ptr(), "strings"))
            .and_then(|()| write_out(strings.add(1), s[1].as_ptr(), "strings"))
            .and_then(|()| write_out(strings.add(2), s[2].as_ptr(), "strings"))
    })
}

/// # Safety
/// `result` is null or live; `path` NUL-terminated.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_uses(
    result: *const PtLatexResult,
    path: *const c_char,
) -> c_int {
    // SAFETY: passed on from the caller.
    let Ok(path) = (unsafe { str_arg(path, "path") }) else {
        return 0;
    };
    // SAFETY: passed on from the caller.
    unsafe {
        query(result, 0, |r| {
            Some(c_int::from(r.built.uses.contains(path)))
        })
    }
}

/// The text of a project file as the build had it, owned by the result; PT_ERR_NOT_FOUND for
/// none.
///
/// # Safety
/// `result` is null or live; `path` NUL-terminated; the out pointers valid for writes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_source_text(
    result: *const PtLatexResult,
    path: *const c_char,
    text: *mut *const c_char,
    len: *mut usize,
) -> c_int {
    // SAFETY: passed on from the caller.
    let found = unsafe { str_arg(path, "path") }.and_then(|path| {
        // SAFETY: passed on from the caller.
        let result = unsafe { result.as_ref() }.ok_or_else(|| Error::argument("result is null"))?;
        result
            .built
            .texts
            .get(path)
            .ok_or_else(|| Error::not_found(path.to_owned()))
    });
    // SAFETY: passed on from the caller.
    code(found.and_then(|t| unsafe {
        write_out(text, t.as_ptr().cast::<c_char>(), "text")
            .and_then(|()| write_out(len, t.len(), "len"))
    }))
}

/// Writes up to `capacity` items to `out` (none when it is null) and gives how many there are.
///
/// # Safety
/// `out` is null or valid for `capacity` writes.
unsafe fn write_all<T, C>(
    found: &[T],
    out: *mut C,
    capacity: usize,
    convert: impl Fn(&T) -> C,
) -> usize {
    if !out.is_null() {
        for (i, item) in found.iter().take(capacity).enumerate() {
            // SAFETY: the caller promises room for `capacity` items.
            unsafe { out.add(i).write(convert(item)) };
        }
    }
    found.len()
}

/// Where a UTF-16 position of a project file shows, once on each page that shows it.
///
/// # Safety
/// `result` is null or live; `path` NUL-terminated; `out` null or valid for `capacity` writes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_carets(
    result: *const PtLatexResult,
    path: *const c_char,
    position: usize,
    out: *mut PtCaret,
    capacity: usize,
) -> usize {
    // SAFETY: passed on from the caller.
    let Ok(path) = (unsafe { str_arg(path, "path") }) else {
        return 0;
    };
    // SAFETY: passed on from the caller.
    unsafe {
        query(result, 0, |r| {
            let carets = r.built.carets(path, position);
            Some(write_all(&carets, out, capacity, |c| PtCaret {
                page: c.page,
                x: c.x,
                top: c.top,
                height: c.height,
                exact: c_int::from(c.exact),
            }))
        })
    }
}

/// The areas the UTF-16 range [from, to) of a project file covers on the pages.
///
/// # Safety
/// `result` is null or live; `path` NUL-terminated; `out` null or valid for `capacity` writes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_selection(
    result: *const PtLatexResult,
    path: *const c_char,
    from: usize,
    to: usize,
    out: *mut PtArea,
    capacity: usize,
) -> usize {
    // SAFETY: passed on from the caller.
    let Ok(path) = (unsafe { str_arg(path, "path") }) else {
        return 0;
    };
    // SAFETY: passed on from the caller.
    unsafe {
        query(result, 0, |r| {
            let areas = r.built.selection(path, from, to);
            Some(write_all(&areas, out, capacity, |a| PtArea {
                page: a.page,
                x: a.x,
                y: a.y,
                width: a.width,
                height: a.height,
            }))
        })
    }
}

/// The source place nearest a point on a page: its path (owned by the result), UTF-16
/// position, and whether exact and aside; PT_ERR_NOT_FOUND where the page shows no project text.
///
/// # Safety
/// `result` is null or live; the out pointers valid for writes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_position_at(
    result: *const PtLatexResult,
    page: usize,
    x: f64,
    y: f64,
    path: *mut *const c_char,
    position: *mut usize,
    exact: *mut c_int,
    aside: *mut c_int,
) -> c_int {
    // SAFETY: the caller promises the pointer is null or valid.
    let Some(result) = (unsafe { result.as_ref() }) else {
        return code(Err(Error::argument("result is null")));
    };
    let Some(place) = catch(|| Ok(result.built.place_at(page, x, y)))
        .ok()
        .flatten()
    else {
        return code(Err(Error::not_found("no project text on that page")));
    };
    let name = result.path_string(&place.path);
    // SAFETY: the caller promises the out pointers are valid for writes.
    code(unsafe {
        write_out(path, name, "path")
            .and_then(|()| write_out(position, place.position, "position"))
            .and_then(|()| write_out(exact, c_int::from(place.exact), "exact"))
            .and_then(|()| write_out(aside, c_int::from(place.aside), "aside"))
    })
}

/// Where the element the label `name` marks starts (Compiled::label_place): *path owned by the
/// result.
///
/// # Safety
/// `result` is null or live; `name` is a C string; the out pointers are valid for writes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_result_label_place(
    result: *const PtLatexResult,
    name: *const c_char,
    path: *mut *const c_char,
    position: *mut usize,
) -> c_int {
    // SAFETY: the caller promises the pointers are null or valid.
    let (Some(result), Ok(name)) = (unsafe { result.as_ref() }, unsafe { str_arg(name, "name") })
    else {
        return code(Err(Error::argument("result or name is null")));
    };
    let Some((file, at)) = result.built.label_place(name) else {
        return code(Err(Error::not_found("no such label")));
    };
    let file = result.path_string(&file);
    // SAFETY: the caller promises the out pointers are valid for writes.
    code(unsafe {
        write_out(path, file, "path").and_then(|()| write_out(position, at, "position"))
    })
}
