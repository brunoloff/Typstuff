//! The LaTeX corpus (tests/latex) built by PhiTeX through LatexWorld, as the app builds it: each
//! document's pages and diagnostics, an edit built again, and the timings printed
//! (`cargo test --features latex --test latex_world -- --nocapture`). Needs TeX Live.
#![cfg(feature = "latex")]

use std::path::{Path, PathBuf};
use std::time::Instant;

use typstuff_typst::latex::{Compiled, LatexWorld, Options};

fn corpus(project: &str) -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../tests/latex")
        .join(project)
}

/// A world with a corpus project's files, its main file main.tex.
fn world(project: &str) -> LatexWorld {
    let cache = Path::new(env!("CARGO_TARGET_TMPDIR")).join("latex-cache");
    let mut world = LatexWorld::new(Options {
        cache,
        threads: 2,
        allow_downloads: false,
        default_program: "pdflatex",
    });
    let root = corpus(project);
    for path in files(&root) {
        let name = path
            .strip_prefix(&root)
            .unwrap()
            .to_string_lossy()
            .into_owned();
        let bytes = std::fs::read(&path).unwrap();
        match String::from_utf8(bytes) {
            Ok(text) => world.set_text(&name, text),
            Err(bytes) => world.set_bytes(&name, bytes.into_bytes()),
        }
    }
    world.set_main("main.tex");
    world
}

fn files(dir: &Path) -> Vec<PathBuf> {
    let mut out = Vec::new();
    for entry in std::fs::read_dir(dir).unwrap().flatten() {
        let path = entry.path();
        if path.is_dir() {
            out.extend(files(&path));
        } else {
            out.push(path);
        }
    }
    out
}

fn build(world: &mut LatexWorld, what: &str) -> Compiled {
    let started = Instant::now();
    let built = world.compile().unwrap_or_else(|e| panic!("{what}: {e}"));
    println!(
        "{what}: {} pages in {:.0} ms",
        built.pages.len(),
        started.elapsed().as_secs_f64() * 1e3
    );
    let errors: Vec<_> = built.diagnostics.iter().filter(|d| d.error).collect();
    assert!(errors.is_empty(), "{what}: {errors:?}");
    assert!(!built.pages.is_empty(), "{what}: no pages");
    built
}

#[test]
fn the_corpus_builds_and_edits_build_again() {
    for project in [
        "article",
        "beamer",
        "thesis",
        "verbatim",
        "makeatletter",
        "math",
    ] {
        let mut world = world(project);
        let first = build(&mut world, &format!("{project} cold"));
        let text = std::fs::read_to_string(corpus(project).join("main.tex")).unwrap();
        let at = text.rfind("\\end{document}").unwrap();
        let at16 = text[..at].encode_utf16().count();
        world
            .edit("main.tex", at16, at16, "One more sentence.\n")
            .unwrap();
        let second = build(&mut world, &format!("{project} edit"));
        assert!(second.pages.len() >= first.pages.len());
        let image = second.render(0, 1.0).expect("page 1 drawn");
        assert!(image.width > 100 && image.data.len() == (image.width * image.height * 4) as usize);
    }
}

#[test]
fn errors_are_placed_in_the_source_and_warnings_come_later() {
    let mut world = world("math");
    build(&mut world, "math");
    let text = std::fs::read_to_string(corpus("math").join("main.tex")).unwrap();
    let at = text.find("Dollars").unwrap();
    let at16 = text[..at].encode_utf16().count();
    world
        .edit("main.tex", at16, at16, "\\nosuchcommand ")
        .unwrap();
    let broken = world.compile().unwrap();
    let error = broken
        .diagnostics
        .iter()
        .find(|d| d.error)
        .expect("an error");
    assert_eq!(error.path, "main.tex");
    assert!(
        error.message.contains("Undefined control sequence"),
        "{error:?}"
    );
    assert!(
        error.start <= at16 && at16 < error.end + 16,
        "{error:?} at {at16}"
    );
    let caret = *broken
        .carets("main.tex", at16)
        .first()
        .expect("the error's place shows");
    assert_eq!(caret.page, 0);
    assert!(
        caret.x > 50.0 && caret.top > 50.0 && caret.height > 5.0,
        "{caret:?}"
    );
    let later = world.warnings(&broken).expect("the warnings");
    assert!(
        !broken.carets("main.tex", at16).is_empty(),
        "the caret after the warnings were made"
    );
    assert!(later.iter().any(|d| d.error), "{later:?}");
}

#[test]
fn xelatex_builds_with_its_fonts() {
    let mut world = world("xelatex");
    let built = build(&mut world, "xelatex cold");
    assert!(built.pdf.starts_with(b"%PDF"));
    assert!(built.render(0, 1.0).is_some());
}

#[test]
fn lualatex_is_said_plainly() {
    let mut world = LatexWorld::new(Options {
        cache: std::env::temp_dir(),
        threads: 1,
        allow_downloads: false,
        default_program: "pdflatex",
    });
    world.set_text(
        "main.tex",
        "% !TEX program = lualatex\n\\documentclass{article}".into(),
    );
    world.set_main("main.tex");
    let Err(why) = world.compile() else {
        panic!("built")
    };
    assert!(why.contains("LuaLaTeX"), "{why}");
}

#[test]
fn typed_a_key_at_a_time_the_carets_stay() {
    let mut world = world("math");
    build(&mut world, "math");
    let text = std::fs::read_to_string(corpus("math").join("main.tex")).unwrap();
    let at16 = text[..text.find("Dollars").unwrap()].encode_utf16().count();
    for (i, c) in "\\nosuchcommand ".chars().enumerate() {
        world
            .edit("main.tex", at16 + i, at16 + i, &c.to_string())
            .unwrap();
        let built = world.compile().unwrap();
        assert!(!built.carets("main.tex", at16).is_empty(), "after {i} keys");
    }
}

/// The process's resident memory and its peak, in MB (Linux).
fn memory() -> (u64, u64) {
    let status = std::fs::read_to_string("/proc/self/status").unwrap_or_default();
    let field = |name: &str| {
        status
            .lines()
            .find_map(|l| l.strip_prefix(name))
            .and_then(|v| v.trim().trim_end_matches("kB").trim().parse::<u64>().ok())
            .map_or(0, |kb| kb / 1024)
    };
    (field("VmRSS:"), field("VmHWM:"))
}

/// What a project costs in memory once its format is kept (the app's usual start): one session
/// built and typed in, then a second (a past commit's preview) beside it. Printed; run alone
/// (`--test latex_world memory -- --nocapture`), as the peak is the process's.
#[test]
fn memory_of_one_session_and_a_second_beside_it() {
    build(&mut world("thesis"), "the format, kept"); // made once
    let before = memory();
    let mut first = world("article");
    build(&mut first, "article");
    for i in 0..20 {
        let text = std::fs::read_to_string(corpus("article").join("main.tex")).unwrap();
        let at = text[..text.find("We fit").unwrap()].encode_utf16().count();
        first
            .edit("main.tex", at, at, if i % 2 == 0 { "x" } else { "y" })
            .unwrap();
        first.compile().unwrap();
    }
    let one = memory();
    let mut second = world("article");
    build(&mut second, "article, a second session");
    let two = memory();
    println!("MB resident/peak: before {before:?}, one session {one:?}, two sessions {two:?}");
    // What the sessions add: the tests beside this one share the process and its memory.
    assert!(
        two.0.saturating_sub(before.0) < 1024,
        "{before:?} to {two:?}"
    );
}

/// The UTF-16 position of a needle in a corpus file.
fn unit_of(project: &str, needle: &str) -> usize {
    let text = std::fs::read_to_string(corpus(project).join("main.tex")).unwrap();
    text[..text.find(needle).expect(needle)]
        .encode_utf16()
        .count()
}

#[test]
fn carets_and_clicks_meet_in_the_source() {
    let mut world = world("article");
    let built = build(&mut world, "article");
    let at = unit_of("article", "We fit the model");
    let started = Instant::now();
    let carets = built.carets("main.tex", at);
    println!("a caret in {:?}", started.elapsed());
    assert_eq!(carets.len(), 1, "{carets:?}");
    let caret = carets[0];
    assert!(caret.exact && caret.height > 5.0, "{caret:?}");
    // A click just right of the caret's place, on the line: back at the same place.
    let place = built
        .place_at(caret.page, caret.x + 1.0, caret.top + caret.height / 2.0)
        .expect("a place");
    assert_eq!(
        (place.path.as_str(), place.position, place.exact),
        ("main.tex", at, true),
        "{place:?}"
    );
    // Code shows nothing: faded, at the text after.
    let code = built.carets("main.tex", unit_of("article", "\\usepackage{amsmath}"));
    assert!(code.iter().all(|c| !c.exact), "{code:?}");
}

#[test]
fn a_selection_is_drawn_as_an_editors_over_pages() {
    let mut world = world("beamer");
    let built = build(&mut world, "beamer");
    let from = unit_of("beamer", "First point");
    let to = unit_of("beamer", "Then \\only");
    let started = Instant::now();
    let areas = built.selection("main.tex", from, to);
    println!("a selection over pages in {:?}", started.elapsed());
    let pages: std::collections::BTreeSet<usize> = areas.iter().map(|a| a.page).collect();
    assert!(pages.len() >= 2, "across frames: {areas:?}");
    assert!(areas.iter().all(|a| a.width > 0.0 && a.height > 0.0));
    assert!(built.selection("main.tex", from, from).is_empty());
    assert!(started.elapsed().as_millis() < 200);
}

#[test]
fn carets_inside_math() {
    let mut world = world("math");
    let built = build(&mut world, "math");
    let plus = unit_of("math", "+ b^2 = c^2");
    let carets = built.carets("main.tex", plus);
    assert!(carets.first().is_some_and(|c| c.exact), "{carets:?}");
    let before = built.carets("main.tex", plus - 1)[0];
    assert!(
        before.x < carets[0].x,
        "left to right in math: {before:?} {:?}",
        carets[0]
    );
    let display = built.carets("main.tex", unit_of("math", "\\int_0^1"));
    assert!(!display.is_empty(), "display math too");
}

#[test]
fn a_label_places_its_element() {
    let mut world = world("article");
    let built = build(&mut world, "article");
    let text = std::fs::read_to_string(corpus("article").join("main.tex")).unwrap();
    let (path, at) = built.label_place("eq:model").expect("the label");
    assert_eq!(path, "main.tex");
    let place: String = text
        .encode_utf16()
        .skip(at)
        .take(16)
        .map(|u| u as u8 as char)
        .collect();
    assert!(place.starts_with("\\begin{"), "its environment: {place:?}");
    assert!(built.label_place("no-such-label").is_none());
}

#[test]
fn a_box_too_full_is_a_warning() {
    let mut world = LatexWorld::new(Options {
        cache: Path::new(env!("CARGO_TARGET_TMPDIR")).join("latex-cache"),
        threads: 2,
        allow_downloads: false,
        default_program: "pdflatex",
    });
    world.set_text(
        "main.tex",
        "\\documentclass{article}\n\\begin{document}\n\\hbox to 10pt{Far too many words.}\n\n\\end{document}\n"
            .into(),
    );
    world.set_main("main.tex");
    let built = build(&mut world, "box");
    let all = world.warnings(&built).unwrap_or(built.diagnostics.clone());
    assert!(
        all.iter()
            .chain(&built.diagnostics)
            .any(|d| !d.error && d.message.starts_with("Overfull \\hbox")),
        "{all:?} {:?}",
        built.diagnostics
    );
}

/// A frame's text is drawn on its step pages (the title page holds none of it): exact carets.
#[test]
fn a_frames_text_has_carets() {
    let mut world = world("beamer");
    let built = build(&mut world, "beamer");
    let text = std::fs::read_to_string(corpus("beamer").join("main.tex")).unwrap();
    let at = text[..text.find("First this").unwrap()]
        .encode_utf16()
        .count()
        + 2;
    let exact: Vec<usize> = built
        .carets("main.tex", at)
        .iter()
        .filter(|c| c.exact)
        .map(|c| c.page)
        .collect();
    assert_eq!(exact, [4, 5, 6], "its frame's three steps");
}

/// XeLaTeX's words (XeTeX's native words): each character has its own place, and a click just
/// past one lands on it.
#[test]
fn xelatex_clicks_land_on_their_character() {
    let mut world = world("xelatex");
    let built = build(&mut world, "xelatex");
    let text = std::fs::read_to_string(corpus("xelatex").join("main.tex")).unwrap();
    let at = text[..text.find("aus dem").unwrap()].encode_utf16().count();
    let mut last = f64::MIN;
    for p in at..at + 3 {
        let c = built.carets("main.tex", p)[0];
        assert!(c.exact && c.x > last + 2.0, "{p}: {c:?} after {last}");
        last = c.x;
        let back = built.place_at(c.page, c.x + 0.3, c.top + c.height / 2.0);
        assert_eq!(back.map(|b| b.position), Some(p), "a click just past {p}");
    }
}
