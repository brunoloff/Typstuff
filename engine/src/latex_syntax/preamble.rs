//! The preamble's settings, for the style panel (LaTeX's counterpart of Typst's set rules): the
//! class's options, `geometry`'s, `hyperref`'s setup, the lengths set with `\setlength`, and the
//! font packages. Each is a key=value list where it is written, to edit in place.

use std::ops::Range;

use super::node::{Kind, Node};
use super::parse;
use super::text::{KeyValue, key_values};

/// A group of settings: what it is ("class", "geometry", "hyperref", "length", "font"), the
/// command that holds it, its list's inside when it has one (where items are added), and its
/// items.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Settings {
    pub group: &'static str,
    pub command: Range<usize>,
    pub list: Option<Range<usize>>,
    pub items: Vec<KeyValue>,
}

const FONT_PACKAGES: &[&str] = &[
    "lmodern",
    "times",
    "mathptmx",
    "newtxtext",
    "newtxmath",
    "palatino",
    "mathpazo",
    "libertine",
    "libertinus",
    "charter",
    "helvet",
    "fontspec",
    "sourcesanspro",
    "kpfonts",
];

/// The settings of the text's preamble (before `\begin{document}`), in order.
pub fn settings(text: &str) -> Vec<Settings> {
    let end = text.find("\\begin{document}").unwrap_or(text.len());
    let root = parse(&text[..end]);
    let mut out = Vec::new();
    for node in root.children.iter().filter(|n| n.kind == Kind::Command) {
        if let Some(found) = settings_of(node, text) {
            out.push(found);
        }
    }
    out
}

fn settings_of(node: &Node, text: &str) -> Option<Settings> {
    let name = node.command_name(text)?;
    let optional = node
        .children
        .iter()
        .find(|c| c.kind == Kind::OptionalArg)
        .map(Node::inside);
    let groups: Vec<Range<usize>> = node.groups().map(Node::inside).collect();
    let package = groups.first().map(|g| text[g.clone()].trim());
    let (group, list) = match (name, package) {
        ("\\documentclass", _) => ("class", optional),
        ("\\usepackage", Some("geometry")) => ("geometry", optional),
        ("\\geometry", _) => ("geometry", groups.first().cloned()),
        ("\\usepackage", Some("hyperref")) => ("hyperref", optional),
        ("\\hypersetup", _) => ("hyperref", groups.first().cloned()),
        ("\\setlength", _) if groups.len() == 2 => {
            let item = KeyValue {
                key: groups[0].clone(),
                value: Some(groups[1].clone()),
            };
            return Some(Settings {
                group: "length",
                command: node.range.clone(),
                list: None,
                items: vec![item],
            });
        }
        ("\\usepackage", Some(p)) if FONT_PACKAGES.contains(&p) => ("font", optional),
        _ => return None,
    };
    let items = list
        .clone()
        .map(|l| key_values(text, l))
        .unwrap_or_default();
    Some(Settings {
        group,
        command: node.range.clone(),
        list,
        items,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_preambles_settings() {
        let text = "\\documentclass[11pt,a4paper]{article}\n\\usepackage[margin=2cm]{geometry}\n\
                    \\usepackage{lmodern}\n\\setlength{\\parindent}{0pt}\n\\hypersetup{colorlinks=true}\n\
                    \\usepackage{amsmath}\n\\begin{document}\\setlength{\\parskip}{1em}";
        let found = settings(text);
        let groups: Vec<&str> = found.iter().map(|s| s.group).collect();
        assert_eq!(groups, ["class", "geometry", "font", "length", "hyperref"]);
        let class = &found[0];
        assert_eq!(&text[class.items[0].key.clone()], "11pt");
        assert_eq!(&text[found[1].items[0].value.clone().unwrap()], "2cm");
        assert_eq!(found[2].list, None, "a font package without options");
        let length = &found[3].items[0];
        assert_eq!(
            (
                &text[length.key.clone()],
                &text[length.value.clone().unwrap()]
            ),
            ("\\parindent", "0pt")
        );
    }
}
