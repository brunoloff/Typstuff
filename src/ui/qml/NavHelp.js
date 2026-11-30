.pragma library

// What a place in the source names, for going to definitions and to a label's references:
// {kind, name, start, end} with kind "ref" (`@name`), "label" (`<name>`), "path" (a string, as
// an include's) or "name" (an identifier), the range being all of it; null for none.
function tokenAt(text, position) {
    const lineStart = text.lastIndexOf("\n", position - 1) + 1
    let lineEnd = text.indexOf("\n", position)
    if (lineEnd < 0)
        lineEnd = text.length
    const line = text.slice(lineStart, lineEnd)
    const at = position - lineStart
    const kinds = [
        ["ref", /@([\w\-.:]*[\w\-])/g],
        ["label", /<([\w\-.:]*[\w\-])>/g],
        ["path", /"([^"]*)"/g],
        ["name", /[A-Za-z_][\w\-]*/g],
    ]
    for (const [kind, pattern] of kinds) {
        let found
        while ((found = pattern.exec(line)) !== null) {
            const start = found.index
            const end = start + found[0].length
            if (start <= at && at <= end)
                return { kind: kind, name: found[1] !== undefined ? found[1] : found[0],
                         start: lineStart + start, end: lineStart + end }
        }
    }
    return null
}

// The label a place is on (as `<name>` or `@name`), or "".
function labelAt(text, position) {
    const token = tokenAt(text, position)
    return token && (token.kind === "ref" || token.kind === "label") ? token.name : ""
}
