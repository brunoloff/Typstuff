//! Without TeX Live (no `tex` on PATH) and without downloads, a LaTeX build says what to do. A
//! binary of its own: it empties PATH for its process.
#![cfg(feature = "latex")]

use typstuff_typst::latex::{LatexWorld, Options};

#[test]
fn without_tex_live_or_downloads_it_says_what_to_do() {
    // SAFETY: this test binary has this one test, so no other thread reads the environment.
    unsafe { std::env::set_var("PATH", "") };
    let mut world = LatexWorld::new(Options {
        cache: std::env::temp_dir(),
        threads: 1,
        allow_downloads: false,
        default_program: "pdflatex",
    });
    world.set_text(
        "main.tex",
        "\\documentclass{article}\\begin{document}x\\end{document}".into(),
    );
    world.set_main("main.tex");
    let Err(why) = world.compile() else {
        panic!("built without TeX Live")
    };
    assert!(
        why.contains("install TeX Live") && why.contains("allow downloads"),
        "{why}"
    );
}
