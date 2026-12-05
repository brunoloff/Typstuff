//! LaTeX worlds and their builds (the `latex` feature): crate::latex for C.

use std::ffi::{CString, c_char, c_int};
use std::path::PathBuf;

use serde_json::json;

use super::latex_result::PtLatexResult;
use super::{bytes_arg, c_string, catch, free, into_raw, query, str_arg, text_arg};
use crate::error::{Error, Result};
use crate::latex::{Diagnostic, LatexWorld, Options, PROGRAMS};

/// PtLatexWorld: a world and the last error of a call on it.
pub struct PtLatexWorld {
    world: LatexWorld,
    last_error: CString,
}

impl PtLatexWorld {
    /// Runs `f`, keeping a failure's message, as it is, for pt_latex_world_last_error.
    ///
    /// # Safety
    /// `world` is null or a live world.
    unsafe fn with<T>(
        world: *mut PtLatexWorld,
        f: impl FnOnce(&mut LatexWorld) -> std::result::Result<T, String>,
    ) -> Result<T> {
        // SAFETY: the caller promises the pointer is null or valid.
        let Some(world) = (unsafe { world.as_mut() }) else {
            return Err(Error::argument("world is null"));
        };
        world.last_error = CString::default();
        let result = catch(|| Ok(f(&mut world.world))).and_then(|r| r.map_err(Error::not_found));
        if let Err(err) = &result {
            let message = match err {
                Error::NotFound(why) => why.clone(),
                other => other.to_string(),
            };
            world.last_error = c_string(&message);
        }
        result
    }
}

fn code(result: Result<()>) -> c_int {
    super::status(result)
}

/// # Safety
/// `cache_dir` and `default_program` are NUL-terminated strings.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_world_new(
    cache_dir: *const c_char,
    threads: usize,
    allow_downloads: c_int,
    default_program: *const c_char,
) -> *mut PtLatexWorld {
    into_raw(catch(|| {
        // SAFETY: passed on from the caller.
        let cache = PathBuf::from(unsafe { str_arg(cache_dir, "cache_dir") }?);
        // SAFETY: passed on from the caller.
        let asked = unsafe { str_arg(default_program, "default_program") }?;
        let default_program = PROGRAMS.into_iter().find(|p| *p == asked).ok_or_else(|| {
            Error::argument(format!(
                "{asked} is not an engine typstuff runs: pdflatex or xelatex"
            ))
        })?;
        let world = LatexWorld::new(Options {
            cache,
            threads,
            allow_downloads: allow_downloads != 0,
            default_program,
        });
        Ok(Some(PtLatexWorld {
            world,
            last_error: CString::default(),
        }))
    }))
}

/// # Safety
/// `world` is null or live, not used afterwards.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_world_free(world: *mut PtLatexWorld) {
    // SAFETY: passed on from the caller.
    unsafe { free(world) }
}

/// # Safety
/// `world` is null or live.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_world_last_error(world: *const PtLatexWorld) -> *const c_char {
    // SAFETY: passed on from the caller.
    unsafe { query(world, std::ptr::null(), |w| Some(w.last_error.as_ptr())) }
}

/// # Safety
/// Pointers are null or valid, strings NUL-terminated.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_world_set_main(
    world: *mut PtLatexWorld,
    path: *const c_char,
) -> c_int {
    // SAFETY: passed on from the caller.
    let path = unsafe { str_arg(path, "path") };
    // SAFETY: passed on from the caller.
    code(path.and_then(|path| unsafe {
        PtLatexWorld::with(world, |w| {
            w.set_main(path);
            Ok(())
        })
    }))
}

/// # Safety
/// Pointers are null or valid; `utf8` points to `len` bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_world_set_text(
    world: *mut PtLatexWorld,
    path: *const c_char,
    utf8: *const c_char,
    len: usize,
) -> c_int {
    // SAFETY: passed on from the caller.
    let args = unsafe { str_arg(path, "path").and_then(|p| Ok((p, text_arg(utf8, len)?))) };
    // SAFETY: passed on from the caller.
    code(args.and_then(|(p, t)| unsafe {
        PtLatexWorld::with(world, |w| {
            w.set_text(p, t.to_owned());
            Ok(())
        })
    }))
}

/// # Safety
/// Pointers are null or valid; `utf8` points to `len` bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_world_edit(
    world: *mut PtLatexWorld,
    path: *const c_char,
    start: usize,
    end: usize,
    utf8: *const c_char,
    len: usize,
) -> c_int {
    // SAFETY: passed on from the caller.
    let args = unsafe { str_arg(path, "path").and_then(|p| Ok((p, text_arg(utf8, len)?))) };
    // SAFETY: passed on from the caller.
    code(args.and_then(|(p, t)| unsafe { PtLatexWorld::with(world, |w| w.edit(p, start, end, t)) }))
}

/// # Safety
/// Pointers are null or valid; `data` points to `len` bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_world_set_bytes(
    world: *mut PtLatexWorld,
    path: *const c_char,
    data: *const u8,
    len: usize,
) -> c_int {
    // SAFETY: passed on from the caller.
    let args = unsafe { str_arg(path, "path").and_then(|p| Ok((p, bytes_arg(data, len)?))) };
    // SAFETY: passed on from the caller.
    code(args.and_then(|(p, b)| unsafe {
        PtLatexWorld::with(world, |w| {
            w.set_bytes(p, b.to_vec());
            Ok(())
        })
    }))
}

/// # Safety
/// Pointers are null or valid, strings NUL-terminated.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_world_remove(
    world: *mut PtLatexWorld,
    path: *const c_char,
) -> c_int {
    // SAFETY: passed on from the caller.
    let path = unsafe { str_arg(path, "path") };
    // SAFETY: passed on from the caller.
    code(path.and_then(|path| unsafe {
        PtLatexWorld::with(world, |w| {
            w.remove(path);
            Ok(())
        })
    }))
}

/// # Safety
/// `world` is null or live.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_world_slow_build_ahead(world: *const PtLatexWorld) -> c_int {
    // SAFETY: passed on from the caller.
    unsafe { query(world, 0, |w| Some(c_int::from(w.world.slow_build_ahead()))) }
}

/// # Safety
/// `world` is null or live.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_world_compile(world: *mut PtLatexWorld) -> *mut PtLatexResult {
    // SAFETY: passed on from the caller.
    let built = unsafe { PtLatexWorld::with(world, LatexWorld::compile) };
    into_raw(built.map(|built| Some(PtLatexResult::new(built))))
}

/// # Safety
/// `world` and `result` are null or live; `result` was built by `world`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_world_warnings(
    world: *mut PtLatexWorld,
    result: *const PtLatexResult,
) -> *mut c_char {
    // SAFETY: passed on from the caller.
    let Some(result) = (unsafe { result.as_ref() }) else {
        return std::ptr::null_mut();
    };
    if !result.built.warnings_pending {
        return std::ptr::null_mut();
    }
    // SAFETY: passed on from the caller.
    let found = unsafe { PtLatexWorld::with(world, |w| Ok(w.warnings(&result.built))) };
    match found {
        Ok(Some(all)) => {
            c_string(&json!(all.iter().map(diagnostic_json).collect::<Vec<_>>()).to_string())
                .into_raw()
        }
        _ => std::ptr::null_mut(),
    }
}

fn diagnostic_json(d: &Diagnostic) -> serde_json::Value {
    json!({"error": d.error, "message": d.message, "hints": d.hints, "path": d.path,
           "start": d.start, "end": d.end})
}
