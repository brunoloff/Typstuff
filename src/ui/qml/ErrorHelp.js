.pragma library

// What to say about a compile diagnostic beyond Typst's own words: its hints, and for the
// slips typing makes most (a < or @ meant as plain text) how to get the plain character.

// The hint lines for a diagnostic ({message, hints}), Typst's first, as one text.
function hints(d) {
    const own = (d.hints || "").replace(/^hint:\s*/i, "")
    const message = d.message || ""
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
    return [own, extra].filter(s => s !== "").join("\n")
}

// The message as a sentence's start: "Unclosed label".
function message(d) {
    const m = d.message || ""
    return m.charAt(0).toUpperCase() + m.slice(1)
}
