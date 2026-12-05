//! What typstuff knows of LaTeX's commands and environments by name.

/// Environments whose body is text as it is, ended only by `\end{name}`.
pub fn is_verbatim_environment(name: &str) -> bool {
    matches!(
        name,
        "verbatim"
            | "verbatim*"
            | "Verbatim"
            | "Verbatim*"
            | "BVerbatim"
            | "lstlisting"
            | "minted"
            | "comment"
            | "filecontents"
            | "filecontents*"
    )
}

/// Environments typeset as math.
pub fn is_math_environment(name: &str) -> bool {
    let base = name.trim_end_matches('*');
    matches!(
        base,
        "equation"
            | "align"
            | "alignat"
            | "flalign"
            | "gather"
            | "multline"
            | "eqnarray"
            | "displaymath"
            | "math"
            | "dmath"
            | "dgroup"
    )
}

/// Commands whose argument is text as it is, between a delimiter repeated: `\verb|x|`.
pub fn is_verb_command(name: &str) -> bool {
    matches!(name, "\\verb" | "\\lstinline" | "\\mintinline" | "\\Verb")
}

/// Sectioning commands and their rank: `\part` 1 down to `\subparagraph` 7; beamer's frame
/// titles below them.
pub fn section_rank(name: &str) -> Option<i32> {
    Some(match name {
        "\\part" => 1,
        "\\chapter" => 2,
        "\\section" => 3,
        "\\subsection" => 4,
        "\\subsubsection" => 5,
        "\\paragraph" => 6,
        "\\subparagraph" => 7,
        "\\frametitle" => 8,
        _ => return None,
    })
}

/// Commands that refer to labels.
pub fn is_reference(name: &str) -> bool {
    matches!(
        name,
        "\\ref"
            | "\\eqref"
            | "\\pageref"
            | "\\autoref"
            | "\\cref"
            | "\\Cref"
            | "\\cpageref"
            | "\\Cpageref"
            | "\\nameref"
            | "\\vref"
            | "\\Vref"
            | "\\vpageref"
            | "\\labelcref"
            | "\\crefrange"
            | "\\Crefrange"
            | "\\hyperref"
    )
}

/// Commands that cite bibliography entries.
pub fn is_citation(name: &str) -> bool {
    let base = name.trim_start_matches('\\').to_ascii_lowercase();
    base.ends_with("cite")
        || base.ends_with("cites")
        || matches!(
            base.as_str(),
            "citeauthor" | "citeyear" | "citetitle" | "nocite"
        )
}

/// What a command's argument names: "environment", "reference" (a label's), "label",
/// "citation", "file" or "package"; "" for an argument that names nothing.
pub fn argument_role(command: &str, index: usize, optional: bool) -> &'static str {
    match command {
        "\\hyperref" if optional => "reference",
        _ if optional => "",
        "\\begin" | "\\end" if index == 0 => "environment",
        "\\label" if index == 0 => "label",
        "\\input" | "\\include" | "\\subfile" | "\\includegraphics" | "\\addbibresource"
        | "\\bibliography" | "\\lstinputlisting" | "\\includeonly"
            if index == 0 =>
        {
            "file"
        }
        "\\usepackage" | "\\RequirePackage" if index == 0 => "package",
        _ if is_reference(command) && command != "\\hyperref" => "reference",
        _ if is_citation(command) => "citation",
        _ => "",
    }
}

/// Commands that read or define rather than write prose: their arguments are not checked for
/// spelling.
pub fn is_not_prose(name: &str) -> bool {
    is_reference(name)
        || is_citation(name)
        || matches!(
            name,
            "\\label"
                | "\\begin"
                | "\\end"
                | "\\documentclass"
                | "\\usepackage"
                | "\\RequirePackage"
                | "\\input"
                | "\\include"
                | "\\includeonly"
                | "\\subfile"
                | "\\includegraphics"
                | "\\url"
                | "\\href"
                | "\\bibliography"
                | "\\bibliographystyle"
                | "\\addbibresource"
                | "\\newcommand"
                | "\\renewcommand"
                | "\\providecommand"
                | "\\newenvironment"
                | "\\renewenvironment"
                | "\\def"
                | "\\let"
                | "\\setlength"
                | "\\addtolength"
                | "\\hspace"
                | "\\vspace"
                | "\\color"
                | "\\textcolor"
                | "\\definecolor"
                | "\\pagestyle"
                | "\\thispagestyle"
                | "\\usetheme"
                | "\\usecolortheme"
                | "\\usefonttheme"
                | "\\useinnertheme"
                | "\\useoutertheme"
                | "\\setbeamertemplate"
                | "\\setbeamercolor"
                | "\\setbeamerfont"
                | "\\geometry"
                | "\\hypersetup"
                | "\\lstset"
                | "\\setmainfont"
                | "\\setsansfont"
                | "\\setmonofont"
                | "\\newtheorem"
                | "\\DeclareMathOperator"
                | "\\setcounter"
                | "\\addtocounter"
                | "\\newcounter"
                | "\\setdefaultlanguage"
                | "\\setotherlanguage"
                | "\\setmainlanguage"
                | "\\selectlanguage"
                | "\\graphicspath"
                | "\\ProvidesPackage"
                | "\\ProvidesClass"
                | "\\NeedsTeXFormat"
                | "\\LoadClass"
                | "\\PassOptionsToPackage"
                | "\\usetikzlibrary"
                | "\\tikzset"
                | "\\pgfplotsset"
                | "\\sisetup"
                | "\\newacronym"
                | "\\cline"
                | "\\multicolumn"
                | "\\rule"
                | "\\raisebox"
                | "\\resizebox"
                | "\\scalebox"
        )
}

/// Commands that set up the document rather than write it, coloured as keywords.
pub fn is_keyword(name: &str) -> bool {
    matches!(
        name,
        "\\begin"
            | "\\end"
            | "\\documentclass"
            | "\\usepackage"
            | "\\RequirePackage"
            | "\\newcommand"
            | "\\renewcommand"
            | "\\providecommand"
            | "\\newenvironment"
            | "\\renewenvironment"
            | "\\def"
            | "\\let"
            | "\\input"
            | "\\include"
            | "\\subfile"
            | "\\makeatletter"
            | "\\makeatother"
            | "\\NeedsTeXFormat"
            | "\\ProvidesPackage"
            | "\\ProvidesClass"
            | "\\LoadClass"
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn knows_environments_and_commands() {
        assert!(is_verbatim_environment("lstlisting"));
        assert!(!is_verbatim_environment("itemize"));
        assert!(is_math_environment("align*") && is_math_environment("equation"));
        assert!(!is_math_environment("figure"));
        assert!(is_verb_command("\\verb") && !is_verb_command("\\textbf"));
        assert_eq!(section_rank("\\subsection"), Some(4));
        assert_eq!(section_rank("\\textbf"), None);
        assert!(is_reference("\\cref") && !is_reference("\\cite"));
        assert!(is_citation("\\parencite") && is_citation("\\citeauthor") && !is_citation("\\ref"));
        assert!(
            is_not_prose("\\usepackage") && is_not_prose("\\textcite") && !is_not_prose("\\emph")
        );
        assert!(is_keyword("\\documentclass") && !is_keyword("\\section"));
    }
}
