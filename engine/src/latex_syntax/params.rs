//! The call inspector's catalog for LaTeX: the commands whose arguments it edits, their
//! parameters (key=value options in `[…]`, positional arguments in `{…}`), and a command's
//! arguments read as the inspector's items.

use std::ops::Range;

use super::around::Call;
use super::text::key_values;

/// A parameter: its key (or, positional, the argument it names), what it takes ("length",
/// "bool", "int", "float", or "text" for anything), a value to start it with, and what it does.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Param {
    pub name: &'static str,
    pub kind: &'static str,
    pub positional: bool,
    pub start: &'static str,
    pub docs: &'static str,
}

const fn key(
    name: &'static str,
    kind: &'static str,
    start: &'static str,
    docs: &'static str,
) -> Param {
    Param {
        name,
        kind,
        positional: false,
        start,
        docs,
    }
}

const fn group(name: &'static str, kind: &'static str, docs: &'static str) -> Param {
    Param {
        name,
        kind,
        positional: true,
        start: "",
        docs,
    }
}

const MARGIN: &str = "2cm";

/// The commands whose arguments the inspector edits, and their parameters.
pub const PARAMS: &[(&str, &[Param])] = &[
    (
        "\\includegraphics",
        &[
            key(
                "width",
                "length",
                "\\linewidth",
                "The image's width (\\linewidth: the line's)",
            ),
            key("height", "length", "5cm", "The image's height"),
            key("scale", "float", "0.5", "A factor of the image's own size"),
            key("angle", "int", "90", "Turned by degrees, anticlockwise"),
            key("page", "int", "1", "The page of a PDF to show"),
            key(
                "trim",
                "text",
                "0 0 0 0",
                "Cut off the left, bottom, right and top: \"1cm 0 0 0\"",
            ),
            key("clip", "bool", "true", "Leave out what trim cuts off"),
            key(
                "keepaspectratio",
                "bool",
                "true",
                "With width and height: fit within both",
            ),
        ],
    ),
    (
        "\\vspace",
        &[group("length", "length", "The vertical space")],
    ),
    (
        "\\hspace",
        &[group("length", "length", "The horizontal space")],
    ),
    (
        "\\hypersetup",
        &[
            key(
                "colorlinks",
                "bool",
                "true",
                "Coloured link text instead of boxes",
            ),
            key("linkcolor", "text", "blue", "Internal links' colour"),
            key("urlcolor", "text", "blue", "Web addresses' colour"),
            key("citecolor", "text", "blue", "Citations' colour"),
            key("pdftitle", "text", "{}", "The PDF's title"),
            key("pdfauthor", "text", "{}", "The PDF's author"),
        ],
    ),
    (
        "\\geometry",
        &[
            key("margin", "length", MARGIN, "All four margins"),
            key("top", "length", MARGIN, "The top margin"),
            key("bottom", "length", MARGIN, "The bottom margin"),
            key("left", "length", MARGIN, "The left margin"),
            key("right", "length", MARGIN, "The right margin"),
            key(
                "paper",
                "text",
                "a4paper",
                "The paper: a4paper, letterpaper…",
            ),
            key("landscape", "bool", "true", "Turned sideways"),
        ],
    ),
];

/// The commands whose key=value list is their `{…}` argument (`\hypersetup{colorlinks}`), not
/// a `[…]` one.
const KEYS_IN_BRACES: &[&str] = &["\\hypersetup", "\\geometry"];

/// The parameters of a command the inspector edits, when the catalog has it.
pub fn params(command: &str) -> Option<&'static [Param]> {
    PARAMS
        .iter()
        .find(|(name, _)| *name == command)
        .map(|(_, p)| *p)
}

/// An argument as the inspector's item: a key=value option (`name` its key; a bare key's value
/// is empty, at its end), or a `{…}` argument (`name` None, `value` inside the braces).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Item {
    pub name: Option<String>,
    pub range: Range<usize>,
    pub value: Range<usize>,
}

/// A catalog command's arguments as items, and its key=value list's `[…]` (or `{…}`) if it has
/// one; None for a command the catalog has not.
pub fn items(source: &str, call: &Call) -> Option<(Vec<Item>, Option<Range<usize>>)> {
    if call.environment {
        return None;
    }
    params(&call.name)?;
    let mut items = Vec::new();
    let mut options = None;
    let braces = KEYS_IN_BRACES.contains(&call.name.as_str());
    for a in &call.arguments {
        if a.optional == braces {
            items.push(Item {
                name: None,
                range: a.range.clone(),
                value: a.inside.clone(),
            });
            continue;
        }
        options.get_or_insert(a.range.clone());
        for kv in key_values(source, a.inside.clone()) {
            let value = kv.value.unwrap_or(kv.key.end..kv.key.end);
            let name = source[kv.key.clone()].to_string();
            items.push(Item {
                name: Some(name),
                range: kv.key.start..value.end,
                value,
            });
        }
    }
    Some((items, options))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::latex_syntax::around::around;

    fn inner(source: &str, at: &str) -> Call {
        around(source, source.find(at).unwrap()).calls.remove(0)
    }

    #[test]
    fn options_are_named_items_and_groups_positional_ones() {
        let s = "\\includegraphics[width=4cm, clip]{a.png}";
        let (items, options) = items(s, &inner(s, "a.png")).unwrap();
        assert_eq!(options, Some(16..33));
        let shown: Vec<_> = items
            .iter()
            .map(|i| (i.name.clone(), &s[i.range.clone()], &s[i.value.clone()]))
            .collect();
        assert_eq!(
            shown,
            [
                (Some("width".into()), "width=4cm", "4cm"),
                (Some("clip".into()), "clip", ""),
                (None, "{a.png}", "a.png")
            ]
        );
    }

    #[test]
    fn commands_the_catalog_has_not_have_no_items() {
        let s = "\\emph{x} \\vspace{1cm}";
        assert!(items(s, &inner(s, "x")).is_none());
        let (found, options) = items(s, &inner(s, "1cm")).unwrap();
        assert_eq!((found.len(), options), (1, None));
        assert_eq!(params("\\vspace").unwrap()[0].name, "length");
    }

    #[test]
    fn some_commands_take_their_keys_in_braces() {
        let s = "\\hypersetup{colorlinks, urlcolor=blue}";
        let (found, options) = items(s, &inner(s, "urlcolor")).unwrap();
        assert_eq!(options, Some(11..38));
        let names: Vec<_> = found.iter().map(|i| i.name.as_deref()).collect();
        assert_eq!(names, [Some("colorlinks"), Some("urlcolor")]);
    }
}
