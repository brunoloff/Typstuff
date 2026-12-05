.pragma library
.import "Tables.js" as Tables

// The table tool strip's edits on a LaTeX tabular (Tables.js does Typst's #table, and this
// reads a tabular into its model, so that its row and column edits serve both): rows end at
// `\\`, cells part at `&`, `\multicolumn{n}{spec}{text}` spans n columns, and the rules
// between rows (\hline, \midrule…) are kept as they are. The header is the first row with a
// rule under it. Positions are UTF-16; table is the inspection's call for the environment.

const tabulars = ["tabular", "tabular*", "tabularx", "longtable", "array"]
const rule = /^\\(hline|toprule|midrule|bottomrule|addlinespace|cline\s*\{[^}]*\}|cmidrule\s*(\([^)]*\))?\s*\{[^}]*\})/

function isTabular(name) { return tabulars.includes(name) }

// The end of the brace group opening at open, or -1.
function groupEnd(t, open) {
    let depth = 0
    for (let i = open; i < t.length; ++i) {
        if (t[i] === "\\") { ++i; continue }
        if (t[i] === "{") ++depth
        else if (t[i] === "}" && --depth === 0) return i + 1
    }
    return -1
}

// Where the body starts and ends, and the column specification's range: {specStart, specEnd,
// bodyStart, bodyEnd}, or null.
function frame(t, table) {
    const m = /^\\begin\s*\{([A-Za-z*]+)\}/.exec(t.slice(table.range.start, table.range.end))
    if (!m)
        return null
    let at = table.range.start + m[0].length
    // tabular* and tabularx take a width first; any [pos] before the specification.
    const groups = m[1] === "tabular*" || m[1] === "tabularx" ? 2 : 1
    let spec = null
    for (let g = 0; g < groups; ++g) {
        while (/[\s\[]/.test(t[at] || "")) at = t[at] === "[" ? t.indexOf("]", at) + 1 : at + 1
        const end = t[at] === "{" ? groupEnd(t, at) : -1
        if (end < 0)
            return null
        spec = { start: at + 1, end: end - 1 }
        at = end
    }
    const close = t.lastIndexOf("\\end", table.range.end)
    return { specStart: spec.start, specEnd: spec.end, bodyStart: at, bodyEnd: close }
}

// A column specification as columns, each with what comes before it (|l, >{\bfseries}c), and
// the rest after the last: {columns, tail}.
function columnsOf(spec) {
    const columns = []
    let at = 0, from = 0
    while (at < spec.length) {
        const c = spec[at]
        if ("@!<>".includes(c) || c === "*")
            at = skipGroups(spec, at + 1, c === "*" ? 2 : 1)
        else if ("pmbw".includes(c) && spec[at + 1] === "{" || c === "X" || "lcrS".includes(c)) {
            at = "pmbw".includes(c) ? skipGroups(spec, at + 1, 1) : at + 1
            columns.push(spec.slice(from, at).trim())
            from = at
        } else
            ++at
    }
    return { columns: columns.length > 0 ? columns : ["l"], tail: spec.slice(from).trim() }
}

function skipGroups(t, at, count) {
    for (let k = 0; k < count && t[at] === "{"; ++k)
        at = groupEnd(t, at)
    return at < 0 ? t.length : at
}

// Splits text at the top-level separator (`&` or `\\`), not \& nor inside braces: [{start, end}].
function splitAt(t, from, to, separator) {
    const parts = []
    let depth = 0, start = from
    for (let i = from; i < to; ++i) {
        if (t[i] === "\\" && !(separator === "\\\\" && t[i + 1] === "\\" && depth === 0)) { ++i; continue }
        if (t[i] === "{") ++depth
        else if (t[i] === "}") --depth
        else if (depth === 0 && t.startsWith(separator, i)) {
            parts.push({ start, end: i })
            start = i + separator.length
            i = start - 1
        }
    }
    parts.push({ start, end: to })
    return parts
}

// A cell's text trimmed, its \multicolumn read: an entry as Tables' model has them.
function cellOf(t, part) {
    const text = t.slice(part.start, part.end)
    const start = part.start + /^\s*/.exec(text)[0].length
    const body = text.trim()
    const m = /^\\multicolumn\s*\{(\d+)\}\s*\{([^}]*)\}\s*\{/.exec(body)
    const span = m ? groupEnd(body, m[0].length - 1) : -1
    if (m && span === body.length)
        return { kind: "cell", body: body.slice(m[0].length, -1), named: [["spec", m[2]]], colspan: Number(m[1]) || 1,
                 rowspan: 1, header: false, start: start + m[0].length, end: start + body.length - 1 }
    return { kind: "cell", body, named: [], colspan: 1, rowspan: 1, header: false, start, end: start + body.length }
}

// The rules at the start of a row's text: [{kind: "other", text}], and where its cells start.
function rulesOf(t, from, to) {
    const rules = []
    for (;;) {
        while (from < to && /\s/.test(t[from])) ++from
        const m = rule.exec(t.slice(from, to))
        if (!m)
            return { rules, from }
        rules.push({ kind: "other", text: m[0] })
        from += m[0].length
    }
}

// A row's cells with empty ones after them up to the columns' count (a short row: "a \\\\").
function padded(row, columns) {
    const last = row[row.length - 1]
    let spanned = row.reduce((n, e) => n + e.colspan, 0)
    for (; spanned < columns; ++spanned)
        row.push({ kind: "cell", body: "", named: [], colspan: 1, rowspan: 1, header: false, start: last.end, end: last.end })
    return row
}

// Reads a tabular: Tables' model ({widths, entries, rows, …}) and its own {spec tail, the
// line's rest after `\\` ([2pt]) dropped}; null when it is not one.
function read(t, table) {
    const f = frame(t, table)
    if (!f)
        return null
    const spec = columnsOf(t.slice(f.specStart, f.specEnd))
    const model = { named: [], widths: spec.columns, tail: spec.tail, headerNamed: [], entries: [], latex: true }
    for (const line of splitAt(t, f.bodyStart, f.bodyEnd, "\\\\")) {
        const from = line.start + (/^\[[^\]\n]*\]/.exec(t.slice(line.start, line.end)) || [""])[0].length
        const lead = rulesOf(t, from, line.end)
        model.entries.push(...lead.rules)
        if (t.slice(lead.from, line.end).trim() !== "")
            model.entries.push(...padded(splitAt(t, lead.from, line.end, "&").map(p => cellOf(t, p)), model.widths.length))
    }
    Tables.place(model)
    const firstRule = model.entries.findIndex(e => e.kind === "cell" && e.row > 0)
    const underFirst = model.entries.slice(0, firstRule < 0 ? model.entries.length : firstRule)
    if (underFirst.some(e => e.kind === "other") && underFirst[underFirst.length - 1].kind === "other")
        Tables.cells(model).filter(e => e.row === 0).forEach(e => { e.header = true })
    return model
}

function cellAt(model, position) { return Tables.cellAt(model, position) }
function indentAt(textOf, position) { return Tables.indentAt(textOf, position) }
function deleteRow(model, cell) { return Tables.deleteRow(model, cell) }
function deleteColumn(model, cell) { return Tables.deleteColumn(model, cell) }
function setWidths(model, widths) { return Tables.setWidths(model, widths) }

// A row of empty cells above or below the cell's; below, after the rules under the cell's row.
function insertRow(model, cell, below) {
    Tables.insertRow(model, cell, below)
    const added = model.entries.filter(e => e.kind === "cell" && e.start === undefined)
    const at = model.entries.indexOf(added[0])
    let after = at + added.length
    while (below && after < model.entries.length && model.entries[after].kind === "other")
        ++after
    model.entries.splice(at, added.length)
    model.entries.splice(after - added.length, 0, ...added)
    added.forEach(e => { e.header = false })
    return model
}

function insertColumn(model, cell, after) {
    Tables.insertColumn(model, cell, after)
    model.widths = model.widths.map(w => w === "auto" ? "l" : w)
    return model
}

// Cells merge to the right (\multicolumn), their texts together; LaTeX has no rowspan of its
// own (multirow is a package), so not down.
function merge(model, cell, direction) {
    if (direction !== "right")
        return null
    const other = Tables.cells(model).find(e => e.row === cell.row && e.col === cell.col + cell.colspan)
    if (!other)
        return null
    cell.colspan += other.colspan
    cell.body = [cell.body, other.body].filter(b => b !== "" && b !== "[]").join(" ")
    model.entries.splice(model.entries.indexOf(other), 1)
    return model
}

function split(model, cell) { return Tables.split(model, cell) }

// The first row as the header: a rule under it (\midrule with booktabs' rules, else \hline),
// or that rule taken away.
function toggleHeader(model) {
    const firstRow = Tables.cells(model).filter(e => e.row === 0)
    const after = model.entries.indexOf(firstRow[firstRow.length - 1]) + 1
    if (firstRow.some(e => e.header))
        model.entries.splice(after, 1)
    else
        model.entries.splice(after, 0, { kind: "other", text: model.entries.some(e => e.text === "\\toprule") ? "\\midrule" : "\\hline" })
    return model
}

// A cell as written: a new cell's "[]" (Tables' empty one) is empty; a span a \multicolumn.
function cellText(e) {
    const body = e.start === undefined && e.body === "[]" ? "" : e.body
    if (e.colspan <= 1)
        return { text: body, at: 0 }
    const spec = (e.named.find(n => n[0] === "spec") || ["spec", "c"])[1]
    const open = "\\multicolumn{" + e.colspan + "}{" + spec + "}{"
    return { text: open + body + "}", at: open.length }
}

// The tabular's specification and body written out, one row a line: {from, to (the range
// written), text, focus (inside the focused cell, from from)}. indent: the \begin line's.
function write(model, focused, indent, t, table) {
    Tables.place(model)
    const f = frame(t, table)
    const pad = indent + "  "
    let text = model.widths.join("") + model.tail + t.slice(f.specEnd, f.bodyStart).replace(/\s+$/, "") + "\n"
    let focus = -1
    let row = null
    for (const e of model.entries) {
        if (e.kind === "other") {
            text += (row !== null ? " \\\\\n" : "") + pad + e.text + "\n"
            row = null
            continue
        }
        text += row === e.row ? " & " : (row !== null ? " \\\\\n" : "") + pad
        row = e.row
        const written = cellText(e)
        if (e === focused)
            focus = text.length + written.text.length - (e.colspan > 1 ? 1 : 0) // the end of its text
        text += written.text
    }
    text += (row !== null ? " \\\\\n" : "") + indent
    return { from: f.specStart, to: f.bodyEnd, text, focus: focus < 0 ? text.length : focus }
}
