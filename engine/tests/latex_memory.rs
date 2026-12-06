//! What a LaTeX project costs in memory, a binary of its own: it reads the process's resident
//! memory, which the tests beside it in a shared binary would add to. Needs TeX Live.
#![cfg(feature = "latex")]

#[path = "engine/latex_fixtures.rs"]
mod latex_fixtures;

use latex_fixtures::{build, corpus, world};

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
/// built and typed in, then a second (a past commit's preview) beside it. Printed
/// (`--test latex_memory -- --nocapture`).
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
