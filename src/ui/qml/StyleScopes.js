.pragma library

// Which set rule applies where, for the Style panel: each rule's scope (the whole document from
// there on, the block it is in, or a show rule's elements) and the rules a later one of the same
// kind in the same scope replaces.

// Whether the line of position i is code in markup (`#let s = "["`): its quotes are strings.
function codeLine(text, i) {
    const lineStart = text.lastIndexOf("\n", i - 1) + 1
    return /^\s*#(let|set|show|import|include)\b/.test(text.slice(lineStart, i))
}

// The innermost bracket open at `start` ({char, at}), or null at the top level. Comments, raw
// text and escapes are left out, and strings in code.
function openBracketAt(text, start) {
    const stack = []
    let i = 0
    while (i < start) {
        const c = text[i]
        const top = stack.length > 0 ? stack[stack.length - 1].char : ""
        if (c === "\\") {
            i += 2
        } else if (c === "/" && (text[i + 1] === "/" || text[i + 1] === "*")) {
            const end = text.indexOf(text[i + 1] === "/" ? "\n" : "*/", i + 2)
            i = end < 0 ? start : end + (text[i + 1] === "/" ? 0 : 2)
        } else if (c === "`" || c === "\"" && (top === "{" || top === "(" || codeLine(text, i))) {
            const end = text.indexOf(c, i + 1)
            i = end < 0 ? start : end + 1
        } else {
            if (c === "[" || c === "{" || c === "(")
                stack.push({ char: c, at: i })
            else if ((c === "]" || c === "}" || c === ")") && stack.length > 0)
                stack.pop()
            ++i
        }
    }
    return stack.length > 0 ? stack[stack.length - 1] : null
}

// The scope of a rule starting at `start`: {key, label}. lineOf(position) gives a line number.
function scopeOf(text, start, lineOf) {
    const lineStart = text.lastIndexOf("\n", start - 1) + 1
    const show = /#?show\s+([^:\n]+?)\s*:\s*$/.exec(text.slice(lineStart, start))
    if (show)
        return { key: "show " + show[1] + "@" + (lineStart + show.index), label: "In " + show[1] + " (show rule, line " + lineOf(lineStart) + ")" }
    const open = openBracketAt(text, start)
    if (!open)
        return { key: "document", label: "Whole document, from each rule on" }
    const owner = /#?([A-Za-z_][\w.-]*)\s*(\([^()]*\))?\s*(=\s*)?$/.exec(text.slice(Math.max(0, open.at - 200), open.at))
    const what = owner ? "#" + owner[1] : "the block"
    return { key: "block@" + open.at, label: "Inside " + what + " (line " + lineOf(open.at) + ")" }
}

// The argument names a rule sets: named ones by name, positional ones by place.
function argNames(rule) {
    let positional = 0
    return (rule.items || []).map(a => a.name ? a.name : "#" + positional++)
}

// The rules grouped by scope, in order of first appearance: [{label, entries: [{rule, line,
// replaced: [names], by}]}], where `replaced` names the arguments a later rule of the same kind in
// the same scope sets again (from line `by` on; all of them when the rule is overridden).
function grouped(text, rules, lineOf) {
    const scoped = rules.map(r => ({ rule: r, scope: scopeOf(text, r.range.start, lineOf), names: argNames(r) }))
    const groups = []
    scoped.forEach((s, i) => {
        let replaced = []
        let by = 0
        for (const later of scoped.slice(i + 1)) {
            if (later.rule.name !== s.rule.name || later.scope.key !== s.scope.key)
                continue
            const again = s.names.filter(n => later.names.indexOf(n) >= 0 && replaced.indexOf(n) < 0)
            if (again.length > 0 && by === 0)
                by = lineOf(later.rule.range.start)
            replaced = replaced.concat(again)
        }
        let group = groups.find(g => g.key === s.scope.key)
        if (!group) {
            group = { key: s.scope.key, label: s.scope.label, entries: [] }
            groups.push(group)
        }
        group.entries.push({ rule: s.rule, line: lineOf(s.rule.range.start), replaced: replaced, by: by,
                             overridden: s.names.length > 0 && replaced.length === s.names.length })
    })
    return groups
}

// What a rule's note says: "" when nothing replaces it.
function note(entry) {
    if (entry.overridden)
        return "Overridden: a later rule (line " + entry.by + ") sets the same again"
    if (entry.replaced.length > 0)
        return entry.replaced.map(n => n.startsWith("#") ? "argument " + (Number(n.slice(1)) + 1) : n).join(", ")
               + " set again by a later rule (line " + entry.by + ")"
    return ""
}

// For a slide deck (its theme's package imported), where the body text's size is set: themes
// set it small next to the titles. "" for other documents.
function deckSizeHint(text) {
    if (/#import\s+"@preview\/typslides:/.test(text))
        return "Body text too small on the slides? typslides takes its size as font-size: "
               + "#show: typslides.with(font-size: 22pt), or add a rule for text here and set its size."
    if (/#import\s+"@preview\/(touying|polylux):/.test(text))
        return "Body text too small on the slides? Add a rule for text here and set its size (22pt reads well)."
    return ""
}
