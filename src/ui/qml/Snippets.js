.pragma library

// The templates that Insert and new slides write: "${}" marks a place to fill in, "${words}" one
// that starts with those words (selected when Tab gets there). The cursor goes to the first;
// Tab goes on to the others (SnippetStops).

// {text, cursor, stops?}: the text without the marks, the first place as the cursor, and the
// other places ([{start, end}] in the text), only when there are some.
function parse(template) {
    const marks = /\$\{([\w\- ^+=]*)\}/g
    const places = []
    let text = ""
    let last = 0
    for (let m = marks.exec(template); m !== null; m = marks.exec(template)) {
        text += template.slice(last, m.index)
        places.push({ start: text.length, end: text.length + m[1].length })
        text += m[1]
        last = marks.lastIndex
    }
    text += template.slice(last)
    const first = places.shift()
    const parsed = { text: text, cursor: first ? first.start : text.length }
    if (places.length > 0)
        parsed.stops = places
    return parsed
}

// The places moved by offset (the text inserted after that many characters).
function shifted(stops, offset) {
    return (stops || []).map(s => ({ start: s.start + offset, end: s.end + offset }))
}
