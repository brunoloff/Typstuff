.pragma library

// What to say about a compile diagnostic beyond the engine's own words: its hints, and for the
// slips typing makes most in Typst (a < or @ meant as plain text) how to get the plain character;
// for TeX's commonest errors, what each usually means.

// The hint lines for a diagnostic ({message, hints}), the engine's first, as one text. language:
// the document's (Workspace.language.id), "typst" unless another is given.
function hints(d, language = "typst") {
    const own = (d.hints || "").replace(/^hint:\s*/i, "")
    const extra = language === "typst" ? typstHint(d.message || "") : language === "latex" ? latexHint(d.message || "") : ""
    return [own, extra].filter(s => s !== "").join("\n")
}

// What to do about one of Typst's messages, or "".
function typstHint(message) {
    let extra = ""
    if (/unclosed label/i.test(message))
        extra = "A < before a letter starts a label like <name>. For a plain <, type \\< (or a space after it)."
    else if (/label `<[^>]*\.[^>]*>` does not exist/.test(message))
        extra = "An @ starts a reference to a label. For a plain @, as in an email address, type \\@."
    else if (/unclosed delimiter/i.test(message))
        extra = "Something opened here ($, *, _, [, ( or {) is not closed. For the plain character, put a \\ before it."
    else if (/unknown font family/i.test(message))
        extra = "This computer does not have that font: install it (and restart typstuff), or choose another "
                + "in Document style (the style button on the left: text, font)."
    return extra
}

// What to do about one of TeX's messages, or "".
function latexHint(message) {
    if (/Undefined control sequence/.test(message))
        return "LaTeX does not know this command: check its spelling, or load the package that defines it "
               + "(\\usepackage{…} before \\begin{document})."
    if (/Environment \S+ undefined/.test(message))
        return "No such environment: check its name, or load its package (or define it with \\newenvironment "
               + "or \\newtheorem)."
    if (/Missing \$ inserted/.test(message))
        return "Math (^, _, or a command like \\alpha) outside $…$, or math that a blank line ended: put it "
               + "between $ and $, or type \\_ and \\^{} for the plain characters."
    if (/Runaway argument|File ended while scanning/.test(message))
        return "A { has no } before the paragraph or the file ends: close it."
    if (/File `[^']*' not found/.test(message))
        return "No such file in the project, nor in TeX Live: check its name and folder (a package's name "
               + "too), or install it."
    if (/font .* (cannot be found|not loadable|not found)/i.test(message))
        return "This computer does not have that font: install it (and restart typstuff), or name another "
               + "in \\setmainfont."
    return ""
}

// The message as a sentence's start: "Unclosed label".
function message(d) {
    const m = d.message || ""
    return m.charAt(0).toUpperCase() + m.slice(1)
}
