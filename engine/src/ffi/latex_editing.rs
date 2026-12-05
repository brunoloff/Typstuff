//! What the LaTeX editor asks of the syntax tree (crate::latex_syntax), as JSON with UTF-16
//! positions: what is at a position, what a text defines, and the commands and environments
//! offered before a document defines any.

use std::ffi::c_char;

use serde_json::{Value, json};

use super::inspect::into_c;
use super::latex::Places;
use super::{catch, text_arg};
use crate::latex_syntax::catalog::{COMMANDS, ENVIRONMENTS};
use crate::latex_syntax::context::{Mode, context_at};
use crate::latex_syntax::definitions::{Defines, definitions};
use crate::latex_syntax::utf16::Utf16;

fn mode_name(mode: Mode) -> &'static str {
    match mode {
        Mode::Prose => "prose",
        Mode::Math => "math",
        Mode::Verbatim => "verbatim",
        Mode::Comment => "comment",
    }
}

fn context_json(text: &str, position: usize) -> Value {
    let places = Places::new(text);
    let context = context_at(text, Utf16::new(text).byte(position));
    let command = context.command.map(|c| {
        json!({"start": places.unit(c.start), "end": places.unit(c.end),
               "name": &text[c]})
    });
    let argument = context.argument.map(|a| {
        let role = crate::latex_syntax::argument_role(&a.command, a.index, a.optional);
        json!({"command": a.command, "index": a.index, "optional": a.optional, "role": role,
               "start": places.unit(a.inside.start), "end": places.unit(a.inside.end)})
    });
    json!({"mode": mode_name(context.mode), "environment": context.environment,
           "command": command, "argument": argument})
}

/// # Safety
/// `utf8` is null (with len 0) or points to len readable bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_context(
    utf8: *const c_char,
    len: usize,
    position: usize,
) -> *mut c_char {
    into_c(catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(utf8, len) }?;
        Ok(context_json(text, position))
    }))
}

/// # Safety
/// `utf8` is null (with len 0) or points to len readable bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_definitions(utf8: *const c_char, len: usize) -> *mut c_char {
    into_c(catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(utf8, len) }?;
        let places = Places::new(text);
        Ok(definitions(text)
            .iter()
            .map(|d| {
                let defines = match d.defines {
                    Defines::Command => "command",
                    Defines::Environment => "environment",
                };
                json!({"defines": defines, "name": d.name, "detail": d.detail,
                       "arguments": d.arguments,
                       "nameStart": places.unit(d.name_range.start),
                       "nameEnd": places.unit(d.name_range.end),
                       "start": places.unit(d.range.start), "end": places.unit(d.range.end)})
            })
            .collect())
    }))
}

#[unsafe(no_mangle)]
pub extern "C" fn pt_latex_catalog() -> *mut c_char {
    let commands: Vec<Value> = COMMANDS
        .iter()
        .map(|c| json!({"name": c.name, "apply": c.apply, "detail": c.detail, "math": c.math}))
        .collect();
    let environments: Vec<Value> = ENVIRONMENTS
        .iter()
        .map(|e| json!({"name": e.name, "detail": e.detail, "math": e.math, "line": e.line}))
        .collect();
    into_c(Ok(
        json!({"commands": commands, "environments": environments}),
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_context_in_utf16() {
        let text = "ü \\ref{fig";
        let found = context_json(text, text.encode_utf16().count());
        assert_eq!(found["mode"], "prose");
        assert_eq!(found["argument"]["role"], "reference");
        assert_eq!(found["argument"]["start"], 7, "UTF-16, after ü");
        let typed = context_json("x $\\al", 6);
        assert_eq!(typed["mode"], "math");
        assert_eq!(typed["command"]["name"], "\\al");
    }
}
