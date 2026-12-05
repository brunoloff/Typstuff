.pragma library

// What a place in the source names, for going to definitions and to a label's references:
// {kind, name, start, end} with kind "ref" (`@name`), "label" (`<name>`), "path" (a string, as
// an include's) or "name" (an identifier), the range being all of it; null for none. LaTeX's
// (language "latex"): "label" (`\label{name}`), "ref" (`\ref{name}` and its kin: the name of
// a list the position is on), "cite" (a citation's key), "path" (`\input{file}` and its kin),
// "name" (an environment's in `\begin{…}`, else a command's, with its backslash).
const typstKinds = [
    ["ref", /@([\w\-.:]*[\w\-])/g],
    ["label", /<([\w\-.:]*[\w\-])>/g],
    ["path", /"([^"]*)"/g],
    ["name", /[A-Za-z_][\w\-]*/g],
]
const latexKinds = [
    ["label", /\\label\{([^}\n]*)\}/g],
    ["ref", /\\(?:[cC]?ref|eqref|[cC]?pageref|autoref|nameref|[vV]ref|labelcref)\*?\{([^}\n]*)\}/g],
    ["cite", /\\[A-Za-z]*cite[a-z]*\*?(?:\[[^\]\n]*\])*\{([^}\n]*)\}/g],
    ["path", /\\(?:input|include|subfile|includegraphics|addbibresource|bibliography)(?:\[[^\]\n]*\])?\{([^}\n]*)\}/g],
    ["name", /\\(?:begin|end)\{([^}\n]*)\}/g],
    ["name", /\\[A-Za-z@]+/g],
]
function tokenAt(text, position, language = "typst") {
    const lineStart = text.lastIndexOf("\n", position - 1) + 1
    let lineEnd = text.indexOf("\n", position)
    if (lineEnd < 0)
        lineEnd = text.length
    const line = text.slice(lineStart, lineEnd)
    const at = position - lineStart
    for (const [kind, pattern] of language === "latex" ? latexKinds : typstKinds) {
        pattern.lastIndex = 0
        let found
        while ((found = pattern.exec(line)) !== null) {
            const start = found.index
            const end = start + found[0].length
            if (start <= at && at <= end)
                return { kind: kind, name: language === "latex" ? keyIn(found, at) : (found[1] ?? found[0]),
                         start: lineStart + start, end: lineStart + end }
        }
    }
    return null
}

// A LaTeX match's name: its group's key the position is on (`\cref{a,b}`), else all of it.
function keyIn(found, at) {
    if (found[1] === undefined)
        return found[0]
    const inside = found.index + found[0].lastIndexOf("{" + found[1]) + 1
    let from = inside
    for (const key of found[1].split(",")) {
        if (at <= from + key.length)
            return key.trim()
        from += key.length + 1
    }
    return found[1].trim()
}

// The label a place is on (as `<name>` or `@name`, LaTeX's `\label{name}` or `\ref{name}`),
// or "".
function labelAt(text, position, language = "typst") {
    const token = tokenAt(text, position, language)
    return token && (token.kind === "ref" || token.kind === "label") ? token.name : ""
}
