//! Which TeX engine a document asks for: `% !TEX program = xelatex` in its first lines, as other
//! editors read it; pdfLaTeX otherwise.

/// The engine's program name (`pdflatex`, `xelatex`), or why the document cannot be built.
pub fn program(text: &str) -> Result<&'static str, String> {
    let asked = text.lines().take(20).find_map(|line| {
        let magic = line
            .trim_start()
            .strip_prefix('%')?
            .trim_start()
            .strip_prefix('!')?;
        let rest = magic.trim_start().strip_prefix("TEX")?.trim_start();
        let rest = rest.strip_prefix("TS-").unwrap_or(rest);
        let value = rest
            .strip_prefix("program")?
            .trim_start()
            .strip_prefix('=')?;
        Some(value.trim().to_ascii_lowercase())
    });
    match asked.as_deref() {
        None | Some("pdflatex" | "pdftex" | "latex") => Ok("pdflatex"),
        Some("xelatex" | "xetex") => Ok("xelatex"),
        Some("lualatex" | "luatex" | "lualatex-dev") => Err(
            "LuaLaTeX is not supported yet (the document asks for it with % !TEX program): \
             use pdfLaTeX or XeLaTeX."
                .to_owned(),
        ),
        Some(other) => Err(format!(
            "% !TEX program = {other} is not a TeX engine typstuff runs: use pdflatex or xelatex."
        )),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_the_magic_comment() {
        assert_eq!(program("\\documentclass{article}"), Ok("pdflatex"));
        assert_eq!(
            program("% !TEX program = xelatex\n\\documentclass{a}"),
            Ok("xelatex")
        );
        assert_eq!(program("%!TEX TS-program = XeLaTeX"), Ok("xelatex"));
        assert_eq!(program("% !TEX program=pdflatex"), Ok("pdflatex"));
        assert!(
            program("% !TEX program = lualatex")
                .unwrap_err()
                .contains("LuaLaTeX")
        );
        assert!(program("% !TEX program = context").is_err());
        assert_eq!(
            program("\\documentclass{a}\n% not: !TEX program = xelatex"),
            Ok("pdflatex")
        );
    }
}
