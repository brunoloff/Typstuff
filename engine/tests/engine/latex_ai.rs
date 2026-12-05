//! typstuff's AI requests in a LaTeX document (`\ai{…}`, `\aiconversation{…}`): the project's
//! typstuff.sty loads the app's drawing of them, which every build is given. Only with the
//! `latex` feature.
#![cfg(feature = "latex")]

use std::path::Path;

use typstuff_typst::latex::{LatexWorld, Options};

const PROJECT_STY: &str = include_str!("../../src/latex/builtin/typstuff.sty");

fn world(main: &str) -> LatexWorld {
    let mut world = LatexWorld::new(Options {
        cache: Path::new(env!("CARGO_TARGET_TMPDIR")).join("latex-cache"),
        threads: 2,
        allow_downloads: false,
        default_program: "pdflatex",
    });
    world.set_text("typstuff.sty", PROJECT_STY.into());
    world.set_text("main.tex", main.into());
    world.set_main("main.tex");
    world
}

#[test]
fn requests_build_with_the_apps_drawing() {
    let mut world = world(
        "\\documentclass{article}\n\\usepackage{typstuff}\n\\begin{document}\n\
         A question \\ai{Why?} here, one answered \\ai{Why?}{Because.} too.\n\n\
         \\aiconversation{Hello?}{Hello.}{And then?}\n\n\\aiconversation\n\nThe end.\n\
         \\end{document}\n",
    );
    let built = world.compile().expect("built");
    let errors: Vec<_> = built.diagnostics.iter().filter(|d| d.error).collect();
    assert!(errors.is_empty(), "{errors:?}");
    assert_eq!(built.pages.len(), 1);
    // Set on the page (the app's drawing), not swallowed (typstuff.sty's own, elsewhere).
    let main = built.texts.get("main.tex").expect("main.tex");
    let at = main[..main.find("And then").unwrap() + 2]
        .encode_utf16()
        .count();
    let caret = built.carets("main.tex", at);
    assert!(
        caret.first().is_some_and(|c| c.exact),
        "the conversation shows: {caret:?}"
    );
}

#[test]
fn without_the_package_a_request_is_an_error() {
    let mut world =
        world("\\documentclass{article}\n\\begin{document}\nA \\ai{question}.\n\\end{document}\n");
    let built = world.compile().expect("built");
    assert!(
        built.diagnostics.iter().any(|d| d.error),
        "\\ai is typstuff.sty's: undefined without it"
    );
}

#[test]
fn a_package_written_after_a_build_that_missed_it_is_found() {
    let mut world = LatexWorld::new(Options {
        cache: Path::new(env!("CARGO_TARGET_TMPDIR")).join("latex-cache"),
        threads: 2,
        allow_downloads: false,
        default_program: "pdflatex",
    });
    world.set_text(
        "main.tex",
        "\\documentclass{article}\n\\usepackage{typstuff}\n\\begin{document}\nA \\ai{q}.\n\\end{document}\n"
            .into(),
    );
    world.set_main("main.tex");
    let missed = world.compile().expect("built");
    assert!(
        missed.diagnostics.iter().any(|d| d.error),
        "typstuff.sty is not there yet"
    );
    world.set_text("typstuff.sty", PROJECT_STY.into());
    let found = world.compile().expect("built");
    let errors: Vec<_> = found.diagnostics.iter().filter(|d| d.error).collect();
    assert!(errors.is_empty(), "written after: {errors:?}");
}
