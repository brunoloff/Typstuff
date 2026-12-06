//! Prose from the tree, for spell checking: the words a document writes, not its commands,
//! math, verbatim text, comments, optional arguments, or the arguments of commands that name
//! rather than write (labels, references, citations, packages, files, lengths).

use super::cache::parsed;
use super::commands::is_not_prose;
use super::node::{Kind, Node};
use super::utf16::Utf16;

/// UTF-16 ranges of a text's prose, in order.
pub fn prose(text: &str) -> Vec<(usize, usize)> {
    let mut ranges = Vec::new();
    walk(&parsed(text).children, text, &mut ranges);
    let utf16 = Utf16::new(text);
    ranges
        .into_iter()
        .map(|(a, b)| (utf16.at(a), utf16.at(b)))
        .collect()
}

fn walk(nodes: &[Node], source: &str, out: &mut Vec<(usize, usize)>) {
    for node in nodes {
        match node.kind {
            Kind::Text => match out.last_mut() {
                Some(last) if last.1 == node.range.start => last.1 = node.range.end,
                _ => out.push((node.range.start, node.range.end)),
            },
            Kind::Command if is_not_prose(node.command_name(source).unwrap_or("")) => {}
            Kind::Command => {
                let groups: Vec<&Node> = node.groups().collect();
                for group in groups {
                    walk(group.inner_children(), source, out);
                }
            }
            Kind::Group => walk(node.inner_children(), source, out),
            Kind::Environment | Kind::Root => walk(&node.children, source, out),
            _ => {}
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn words(text: &str) -> Vec<String> {
        let units: Vec<u16> = text.encode_utf16().collect();
        prose(text)
            .iter()
            .map(|&(a, b)| String::from_utf16(&units[a..b]).unwrap())
            .collect()
    }

    #[test]
    fn the_words_a_document_writes() {
        let text = "\\usepackage[ngerman]{babel}\\section[Shrt]{Tïtle}\\label{sec:wrd}\n\
                    We don't $x y$ \\cite{key} \\emph{in blok} \\verb|vrb| % cmt\n\
                    \\begin{itemize}\\item[lbl] item\\end{itemize}\\begin{verbatim}raw\\end{verbatim}";
        let found = words(text);
        for wanted in ["Tïtle", "We", "don't", "in", "blok", "item"] {
            assert!(
                found.iter().any(|w| w.contains(wanted)),
                "{wanted}: {found:?}"
            );
        }
        for left_out in [
            "ngerman", "babel", "Shrt", "wrd", "x", "key", "vrb", "cmt", "lbl", "itemize", "raw",
        ] {
            assert!(
                found.iter().all(|w| !w.contains(left_out)),
                "{left_out}: {found:?}"
            );
        }
    }

    #[test]
    fn no_prose_in_commands_alone() {
        assert!(prose("\\maketitle\\tableofcontents").is_empty());
        assert!(prose("").is_empty());
    }
}
