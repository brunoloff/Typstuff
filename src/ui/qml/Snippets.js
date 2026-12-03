.pragma library

// The templates that Insert and new slides write: "${}" marks a place to fill in, "${words}" one
// that starts with those words (selected when Tab gets there), "${2:words}" one visited out of
// the text's order (those numbered first, by number; then the others in order). The cursor
// goes to the first; Tab goes on to the others (SnippetStops).

// {text, cursor, stops?}: the text without the marks, the first place as the cursor, and the
// other places ([{start, end}] in the text), only when there are some.
function parse(template) {
    const marks = /\$\{(?:(\d):)?([\w\- ^+=]*)\}/g
    const places = []
    let text = ""
    let last = 0
    for (let m = marks.exec(template); m !== null; m = marks.exec(template)) {
        text += template.slice(last, m.index)
        places.push({ start: text.length, end: text.length + m[2].length, order: m[1] === undefined ? 10 : Number(m[1]),
                      index: places.length })
        text += m[2]
        last = marks.lastIndex
    }
    text += template.slice(last)
    places.sort((a, b) => a.order - b.order || a.index - b.index) // in the text's order within each
    const first = places.shift()
    const parsed = { text: text, cursor: first ? first.start : text.length }
    if (places.length > 0)
        parsed.stops = places.map(p => ({ start: p.start, end: p.end }))
    return parsed
}

// The places moved by offset (the text inserted after that many characters).
function shifted(stops, offset) {
    return (stops || []).map(s => ({ start: s.start + offset, end: s.end + offset }))
}
