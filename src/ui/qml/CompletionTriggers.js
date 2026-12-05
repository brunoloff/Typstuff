.pragma library

// What typing in the source asks of the completion list (EditorPane): "#" the names that can
// follow it; "@" at a word's start in markup a reference's labels and the bibliography's keys
// (as Ctrl+Space and the toolbar's @ do), not in math, code, strings or raw text, where "@" is
// no reference, nor in an address ("a@b") or after a backslash ("\@"). LaTeX's: "\" a
// command's name (not a second one: "\\" breaks a line), "{" and "," what an argument names
// (an environment, a label, a key, a file), the engine saying where there is none.

// The character just typed if it asks for completions ("#" or "@"), else "". last: the two
// characters before the cursor, the one typed last; mode: the toolbar's where it was typed
// ("markup", "math", "code", "raw"); triggers: the language's (Language::completionTriggers),
// Typst's unless others are given. "{}" when a "{" just came with its "}" (typed in pairs):
// the completions are asked for between them.
function asked(last, mode, triggers = "#@") {
    if (last === "{}" && triggers.indexOf("{") >= 0)
        return "{}"
    const typed = last.slice(-1)
    if (typed === "" || triggers.indexOf(typed) < 0)
        return ""
    if (typed === "#" || typed === "{" || typed === ",")
        return typed
    const before = last.length > 1 ? last[0] : ""
    if (typed === "\\")
        return before === "\\" ? "" : typed
    return typed === "@" && mode === "markup" && !/[A-Za-z0-9_\u00C0-\uFFFF\\]/.test(before) ? "@" : ""
}

// Whether what was typed since the list opened still narrows it: a name (LaTeX's with its
// backslash); in a string, up to its end; after "@" (or in LaTeX's braces) a label, whose ":"
// and "." go on ("eq:binomial"), or a path's "/".
function goesOn(typed, inString, reference) {
    if (typed === null)
        return false
    if (inString)
        return /^"?[^"\n]*$/.test(typed)
    return (reference ? /^[A-Za-z0-9_.:\/\-\u00C0-\uFFFF]*$/ : /^\\?[A-Za-z0-9_.\-\u00C0-\uFFFF]*$/).test(typed)
}
