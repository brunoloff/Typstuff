//! The language a LaTeX document is written in, as spelling wants it ("de", "en_GB"): from
//! polyglossia's `\setdefaultlanguage` (or `\setmainlanguage`), else babel's options (its main
//! language is the last, or `main=`), else the class's options.

use std::ops::Range;

use super::cache::parsed;
use super::node::{Kind, Node};
use super::text::key_values;

/// The document's language, if it says.
pub fn document_language(text: &str) -> Option<String> {
    let root = parsed(text);
    let mut found = Found::default();
    walk(&root.children, text, &mut found);
    found.polyglossia.or(found.babel).or(found.class)
}

#[derive(Default)]
struct Found {
    polyglossia: Option<String>,
    babel: Option<String>,
    class: Option<String>,
}

fn walk(nodes: &[Node], source: &str, found: &mut Found) {
    for node in nodes {
        if node.kind == Kind::Command {
            command(node, source, found);
        }
        walk(&node.children, source, found);
    }
}

fn command(node: &Node, source: &str, found: &mut Found) {
    let name = node.command_name(source).unwrap_or("");
    let options = node
        .children
        .iter()
        .find(|c| c.kind == Kind::OptionalArg)
        .map(Node::inside);
    let argument = node.groups().next().map(|g| source[g.inside()].trim());
    match name {
        "\\setdefaultlanguage" | "\\setmainlanguage" if found.polyglossia.is_none() => {
            let variant = options.and_then(|o| option_value(source, o, "variant"));
            found.polyglossia = argument.and_then(|a| code(a, variant.as_deref()));
        }
        "\\usepackage" if argument.is_some_and(|a| a.split(',').any(|p| p.trim() == "babel")) => {
            found.babel = options
                .and_then(|o| main_language(source, o))
                .or(found.babel.take());
        }
        "\\documentclass" => found.class = options.and_then(|o| main_language(source, o)),
        _ => {}
    }
}

/// The last language among options, or the one `main=` names.
fn main_language(source: &str, options: Range<usize>) -> Option<String> {
    let items = key_values(source, options.clone());
    if let Some(main) = option_value(source, options, "main") {
        return code(&main, None);
    }
    items
        .iter()
        .rev()
        .filter(|kv| kv.value.is_none())
        .find_map(|kv| code(&source[kv.key.clone()], None))
}

fn option_value(source: &str, options: Range<usize>, key: &str) -> Option<String> {
    key_values(source, options)
        .into_iter()
        .find(|kv| &source[kv.key.clone()] == key)
        .and_then(|kv| kv.value.map(|v| source[v].to_owned()))
}

/// A babel or polyglossia language name (with polyglossia's variant) as spelling's code.
fn code(name: &str, variant: Option<&str>) -> Option<String> {
    let name = name.to_ascii_lowercase();
    let code = match (name.as_str(), variant) {
        ("english", Some("british" | "uk")) | ("british" | "ukenglish", _) => "en_GB",
        ("english", Some("american" | "us")) | ("american" | "usenglish", _) => "en_US",
        ("english", Some("australian")) | ("australian", _) => "en_AU",
        ("english", Some("canadian")) | ("canadian", _) => "en_CA",
        ("english", Some("newzealand")) | ("newzealand", _) => "en_NZ",
        ("german", Some("austrian")) | ("austrian" | "naustrian", _) => "de_AT",
        ("german", Some("swiss")) | ("swissgerman" | "nswissgerman", _) => "de_CH",
        ("portuguese", Some("brazilian")) | ("brazilian" | "brazil", _) => "pt_BR",
        ("canadien", _) => "fr_CA",
        _ => return base_code(&name).map(str::to_owned),
    };
    Some(code.to_owned())
}

fn base_code(name: &str) -> Option<&'static str> {
    Some(match name {
        "english" => "en",
        "german" | "ngerman" => "de",
        "french" | "francais" | "frenchb" | "acadian" => "fr",
        "spanish" => "es",
        "italian" => "it",
        "portuguese" | "portuges" => "pt",
        "dutch" => "nl",
        "polish" => "pl",
        "russian" => "ru",
        "ukrainian" => "uk",
        "czech" => "cs",
        "slovak" => "sk",
        "swedish" => "sv",
        "danish" => "da",
        "norsk" | "norwegian" | "bokmal" => "nb",
        "nynorsk" => "nn",
        "finnish" => "fi",
        "greek" => "el",
        "turkish" => "tr",
        "catalan" => "ca",
        "hungarian" | "magyar" => "hu",
        "romanian" => "ro",
        "croatian" => "hr",
        "slovene" | "slovenian" => "sl",
        "serbian" => "sr",
        "bulgarian" => "bg",
        "estonian" => "et",
        "latvian" => "lv",
        "lithuanian" => "lt",
        "icelandic" => "is",
        "irish" => "ga",
        "welsh" => "cy",
        "galician" => "gl",
        "basque" => "eu",
        "hebrew" => "he",
        "arabic" => "ar",
        "indonesian" => "id",
        "vietnamese" => "vi",
        "afrikaans" => "af",
        _ => return None,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn babel_takes_the_last_language_or_main() {
        assert_eq!(
            document_language("\\usepackage[english,ngerman]{babel}").as_deref(),
            Some("de")
        );
        assert_eq!(
            document_language("\\usepackage[main=french,english]{babel}").as_deref(),
            Some("fr")
        );
        assert_eq!(
            document_language("\\usepackage[british]{babel}").as_deref(),
            Some("en_GB")
        );
    }

    #[test]
    fn polyglossia_comes_first_then_babel_then_the_class() {
        let text = "\\documentclass[spanish]{article}\\usepackage{babel}\
                    \\setdefaultlanguage[variant=british]{english}";
        assert_eq!(document_language(text).as_deref(), Some("en_GB"));
        let class = "\\documentclass[a4paper,spanish]{article}\\usepackage{babel}";
        assert_eq!(document_language(class).as_deref(), Some("es"));
        assert_eq!(
            document_language("\\setmainlanguage{german}").as_deref(),
            Some("de")
        );
    }

    #[test]
    fn none_when_it_does_not_say() {
        assert_eq!(document_language("\\documentclass[a4paper]{article}"), None);
        assert_eq!(document_language("% \\usepackage[french]{babel}"), None);
        assert_eq!(document_language(""), None);
    }
}
