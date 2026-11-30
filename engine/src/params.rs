//! What Typst's own functions take: their parameters, with the kinds of values each accepts,
//! so that the call inspector can offer a fitting control for each.

use std::sync::LazyLock;

use typst::foundations::{CastInfo, Func, ParamInfo, Repr, Value};
use typst::{Library, LibraryExt};

/// Typst's standard library, where functions are looked up by name.
static LIBRARY: LazyLock<Library> = LazyLock::new(Library::default);

/// One parameter of a function.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Param {
    pub name: String,
    /// Its documentation's first sentence.
    pub docs: String,
    /// Its documentation's first paragraph, as plain text: what a parameter card shows.
    pub about: String,
    pub positional: bool,
    pub named: bool,
    pub required: bool,
    pub variadic: bool,
    pub settable: bool,
    /// The default value, as Typst writes it.
    pub default: Option<String>,
    /// The types of value it accepts, by Typst's short names ("length", "color", "auto", ...).
    pub types: Vec<String>,
    /// The particular values it accepts, as written ("\"cover\"", "top").
    pub options: Vec<String>,
}

/// A function of the standard library by its name as written in a call ("table.cell").
pub fn function(name: &str) -> Option<Func> {
    let mut parts = name.split('.');
    let mut value = LIBRARY.global.scope().get(parts.next()?)?.read().clone();
    for part in parts {
        let scope = match &value {
            Value::Func(func) => func.scope()?,
            Value::Type(ty) => ty.scope(),
            Value::Module(module) => module.scope(),
            _ => return None,
        };
        value = scope.get(part)?.read().clone();
    }
    match value {
        Value::Func(func) => Some(func),
        Value::Type(ty) => ty.constructor().ok(),
        _ => None,
    }
}

/// The parameters of a standard library function, or none for a name it does not have.
pub fn params(name: &str) -> Option<Vec<Param>> {
    let func = function(name)?;
    Some(func.params().filter_map(|info| param(&info)).collect())
}

fn param(info: &ParamInfo) -> Option<Param> {
    let native = info.to_native()?;
    let mut types = Vec::new();
    let mut options = Vec::new();
    accepted(&native.input, &mut types, &mut options);
    Some(Param {
        name: native.name.to_string(),
        docs: first_sentence(native.docs),
        about: plain(first_paragraph(native.docs)),
        positional: native.positional,
        named: native.named,
        required: native.required,
        variadic: native.variadic,
        settable: native.settable,
        default: native.default.map(|f| f().repr().to_string()),
        types,
        options,
    })
}

fn accepted(info: &CastInfo, types: &mut Vec<String>, options: &mut Vec<String>) {
    match info {
        CastInfo::Any => types.push("any".to_string()),
        CastInfo::Value(value, _) => options.push(value.repr().to_string()),
        CastInfo::Type(ty) => types.push(ty.short_name().to_string()),
        CastInfo::Union(all) => all.iter().for_each(|i| accepted(i, types, options)),
    }
}

/// What a standard library function is, in a sentence of plain text ("A raster or vector
/// graphic."); none for a name it does not have.
pub fn summary(name: &str) -> Option<String> {
    let docs = function(name)?.docs()?;
    Some(plain(&first_sentence(docs)))
}

/// Markdown's first paragraph, on one line.
fn first_paragraph(docs: &str) -> &str {
    docs.split("\n\n").next().unwrap_or_default()
}

/// Typst's documentation markup as plain text: `@figure` and `@image.format[formats]`
/// references become their words, `{"png"}` and backticked code their code, emphasis plain.
fn plain(markup: &str) -> String {
    let mut out = String::new();
    let mut rest = markup;
    while let Some(at) = rest.find('@') {
        out.push_str(&rest[..at]);
        let after = &rest[at + 1..];
        let name_len = after
            .find(|c: char| !(c.is_alphanumeric() || c == '.' || c == '-' || c == '_'))
            .unwrap_or(after.len());
        let name = after[..name_len].trim_end_matches('.');
        let tail = &after[name.len()..];
        if let Some(inside) = tail.strip_prefix('[')
            && let Some(close) = inside.find(']')
        {
            out.push_str(&inside[..close]);
            rest = &inside[close + 1..];
        } else {
            out.push_str(name.rsplit('.').next().unwrap_or(name));
            rest = tail;
        }
    }
    out.push_str(rest);
    let out = out.replace("`{", "").replace("}`", "").replace('`', "");
    let out = out.split_whitespace().collect::<Vec<_>>().join(" ");
    out.replace("_Note:_", "Note:")
}

/// Markdown's first sentence, as plain text on one line.
fn first_sentence(docs: &str) -> String {
    let paragraph = docs.split("\n\n").next().unwrap_or_default();
    let line = paragraph.split_whitespace().collect::<Vec<_>>().join(" ");
    let end = line.find(". ").map_or(line.len(), |i| i + 1);
    line[..end].replace('`', "")
}
