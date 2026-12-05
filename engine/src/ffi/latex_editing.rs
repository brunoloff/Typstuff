//! What the LaTeX editor asks of the syntax tree (crate::latex_syntax), as JSON with UTF-16
//! positions: what is at a position, what a text defines, and the commands and environments
//! offered before a document defines any.

use std::ffi::c_char;

use serde_json::{Value, json};

use super::inspect::into_c;
use super::latex::Places;
use super::{catch, text_arg};
use std::ops::Range;

use crate::latex_syntax::around::{Around, Call, around};
use crate::latex_syntax::catalog::{COMMANDS, ENVIRONMENTS};
use crate::latex_syntax::context::{Mode, context_at};
use crate::latex_syntax::definitions::{Defines, definitions};
use crate::latex_syntax::params;
use crate::latex_syntax::preamble::settings;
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

/// A range as {start, end} in UTF-16.
fn range_json(places: &Places, range: &std::ops::Range<usize>) -> Value {
    json!({"start": places.unit(range.start), "end": places.unit(range.end)})
}

/// The reference or citation whose key a position is on: Typst's inspection's shape.
fn reference_json(text: &str, places: &Places, at: usize) -> Value {
    let context = context_at(text, at);
    let Some(argument) = context.argument else {
        return Value::Null;
    };
    let form = match crate::latex_syntax::argument_role(
        &argument.command,
        argument.index,
        argument.optional,
    ) {
        "reference" => "ref",
        "citation" => "cite",
        _ => return Value::Null,
    };
    let inside = argument.inside;
    let start = text[inside.start..at.max(inside.start)]
        .rfind(',')
        .map_or(inside.start, |i| inside.start + i + 1);
    let end = text[at.min(inside.end)..inside.end]
        .find(',')
        .map_or(inside.end, |i| at + i);
    let name = text[start..end].trim();
    let skip = text[start..end].len() - text[start..end].trim_start().len();
    let name_range = start + skip..start + skip + name.len();
    json!({"range": range_json(places, &inside), "name": name,
           "nameRange": range_json(places, &name_range), "supplement": null, "form": form})
}

/// A call the catalog has not, its arguments as Typst's items: a `{…}` a content block, a `[…]`
/// an option list.
fn call_json(places: &Places, c: &Call) -> Value {
    let items: Vec<Value> = c
        .arguments
        .iter()
        .map(|a| {
            let kind = if a.optional {
                "options"
            } else {
                "content block"
            };
            json!({"name": null, "range": range_json(places, &a.range),
                   "value": range_json(places, &a.inside), "kind": kind, "call": null})
        })
        .collect();
    json!({"name": c.name, "range": range_json(places, &c.range),
           "callee": range_json(places, &c.range), "parens": null, "args": null,
           "items": items, "set": false, "params": null, "summary": null,
           "environment": c.environment})
}

/// A catalog command (crate::latex_syntax::params), for the call inspector: its options named
/// items in `parens` (its `[…]`), its `{…}` arguments positional ones, and its parameters.
fn inspected_json(
    places: &Places,
    c: &Call,
    items: &[params::Item],
    options: Option<Range<usize>>,
) -> Value {
    let name_end = c.range.start + c.name.len();
    let items: Vec<Value> = items
        .iter()
        .map(|i| {
            let kind = if i.name.is_some() {
                "named"
            } else {
                "argument"
            };
            json!({"name": i.name, "range": range_json(places, &i.range),
                   "value": range_json(places, &i.value), "kind": kind, "call": null})
        })
        .collect();
    let described: Vec<Value> = params::params(&c.name)
        .unwrap_or_default()
        .iter()
        .map(param_json)
        .collect();
    json!({"name": c.name, "range": range_json(places, &c.range),
           "callee": range_json(places, &(c.range.start..name_end)),
           "parens": options.map(|r| range_json(places, &r)),
           "args": range_json(places, &(name_end..c.range.end)),
           "items": items, "set": false, "params": described, "summary": null,
           "environment": false, "latex": true})
}

/// A parameter in Typst's parameters' shape (pt_inspect's), with the value a new one starts
/// with: "text" takes anything, as written.
fn param_json(p: &params::Param) -> Value {
    let types: Vec<&str> = if p.kind == "text" {
        vec![]
    } else {
        vec![p.kind]
    };
    json!({"name": p.name, "docs": p.docs, "about": "", "positional": p.positional,
           "named": !p.positional, "required": p.positional, "variadic": false,
           "settable": false, "default": null, "start": p.start, "types": types, "options": []})
}

/// What surrounds a position, in Typst's inspection's shape (pt_inspect) with LaTeX's math and
/// link besides.
fn inspection_json(text: &str, position: usize) -> Value {
    let places = Places::new(text);
    let at = Utf16::new(text).byte(position);
    let found: Around = around(text, at);
    let calls: Vec<Value> = found
        .calls
        .iter()
        .map(|c| match params::items(text, c) {
            Some((items, options)) => inspected_json(&places, c, &items, options),
            None => call_json(&places, c),
        })
        .collect();
    let labelled = found.labelled.map(|l| {
        let label = l
            .label
            .map(|r| json!({"range": range_json(&places, &r), "name": &text[r]}));
        json!({"kind": l.kind, "range": range_json(&places, &l.range), "label": label,
               "insert": places.unit(l.insert)})
    });
    let math = found.math.map(|m| {
        json!({"start": places.unit(m.range.start), "end": places.unit(m.range.end),
               "innerStart": places.unit(m.inside.start), "innerEnd": places.unit(m.inside.end),
               "block": m.block})
    });
    let link = found.link.map(|l| {
        let body = l.body.clone().unwrap_or(l.target.end..l.target.end);
        json!({"start": places.unit(l.range.start), "end": places.unit(l.range.end),
               "targetStart": places.unit(l.target.start), "targetEnd": places.unit(l.target.end),
               "bodyStart": places.unit(body.start), "bodyEnd": places.unit(body.end),
               "hasBody": l.body.is_some(), "label": l.label})
    });
    json!({"leaf": "", "mode": mode_name(context_at(text, at).mode), "calls": calls,
           "reference": reference_json(text, &places, at), "labelled": labelled,
           "generated": null, "math": math, "link": link})
}

/// # Safety
/// `utf8` is null (with len 0) or points to len readable bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_inspect(
    utf8: *const c_char,
    len: usize,
    position: usize,
) -> *mut c_char {
    into_c(catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(utf8, len) }?;
        Ok(inspection_json(text, position))
    }))
}

/// The preamble's settings (crate::latex_syntax::preamble), in UTF-16 positions.
fn preamble_json(text: &str) -> Value {
    let places = Places::new(text);
    let part = |r: &std::ops::Range<usize>| json!({"start": places.unit(r.start), "end": places.unit(r.end), "text": &text[r.clone()]});
    settings(text)
        .iter()
        .map(|s| {
            let items: Vec<Value> = s
                .items
                .iter()
                .map(|kv| json!({"key": part(&kv.key), "value": kv.value.as_ref().map(part)}))
                .collect();
            json!({"group": s.group, "start": places.unit(s.command.start),
                   "end": places.unit(s.command.end), "list": s.list.as_ref().map(part),
                   "items": items})
        })
        .collect()
}

/// # Safety
/// `utf8` is null (with len 0) or points to len readable bytes.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pt_latex_preamble(utf8: *const c_char, len: usize) -> *mut c_char {
    into_c(catch(|| {
        // SAFETY: passed on from the caller.
        let text = unsafe { text_arg(utf8, len) }?;
        Ok(preamble_json(text))
    }))
}

/// The project's typstuff.sty: typstuff's AI requests, harmless where it is compiled elsewhere.
const AI_PACKAGE: &std::ffi::CStr = match std::ffi::CStr::from_bytes_with_nul(
    concat!(include_str!("../latex/builtin/typstuff.sty"), "\0").as_bytes(),
) {
    Ok(text) => text,
    Err(_) => panic!("typstuff.sty holds a NUL"),
};

#[unsafe(no_mangle)]
pub extern "C" fn pt_latex_ai_package() -> *const c_char {
    AI_PACKAGE.as_ptr()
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
        let inspected = inspection_json("ü \\href{a.org}{b} $x$ \\cite{k1, k2}", 13);
        assert_eq!(inspected["link"]["targetStart"], 8, "UTF-16");
        assert_eq!(inspected["calls"][0]["name"], "\\href");
        let math = inspection_json("ü \\href{a.org}{b} $x$ \\cite{k1, k2}", 19);
        assert_eq!(
            (
                math["math"]["innerStart"].as_u64(),
                math["math"]["block"].as_bool()
            ),
            (Some(19), Some(false))
        );
        let cite = inspection_json("ü \\href{a.org}{b} $x$ \\cite{k1, k2}", 32);
        assert_eq!(
            (
                cite["reference"]["name"].as_str(),
                cite["reference"]["form"].as_str()
            ),
            (Some("k2"), Some("cite"))
        );
        let typed = context_json("x $\\al", 6);
        assert_eq!(typed["mode"], "math");
        assert_eq!(typed["command"]["name"], "\\al");
    }
}
