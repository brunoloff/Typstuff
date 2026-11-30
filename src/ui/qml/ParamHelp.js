.pragma library

// The parameter card's reasoning, apart from its looks: which call the cursor is in the
// parentheses of, which of its parameters it is on, and which are given. Inspections are as
// TypstEditor.inspect gives them (UTF-16 positions; calls innermost first).

// The call whose parentheses the cursor is inside (innermost), or null; only for functions
// whose parameters are known (Typst's own).
function callAt(inspection, cursor) {
    for (const call of (inspection && inspection.calls) || []) {
        if (!call.parens || !(cursor > call.parens.start && cursor < call.parens.end))
            continue
        return call.params ? call : null // a function of the document's own: nothing to say
    }
    return null
}

// Each argument's parameter name: named ones by their name, positional ones (the trailing
// content blocks too) in order onto the positional parameters, the last variadic one taking
// the rest. [{name, item}], with name "" where nothing fits.
function argumentNames(call) {
    const positional = call.params.filter(p => p.positional)
    let next = 0
    return call.items.map(item => {
        if (item.name !== null && item.name !== undefined)
            return { name: item.name, item: item }
        const param = positional[Math.min(next, positional.length - 1)]
        ++next
        const fits = param && (next <= positional.length || param.variadic)
        return { name: fits ? param.name : "", item: item }
    })
}

// What the card shows for a cursor: {call, params, current, given} with `current` the name of
// the parameter the cursor is on ("" between arguments) and `given` the names in the call, or
// null when the cursor is not in a known call's parentheses.
function focus(inspection, cursor) {
    const call = callAt(inspection, cursor)
    if (!call)
        return null
    const names = argumentNames(call)
    const here = names.find(n => n.item.range.start <= cursor && cursor <= n.item.range.end)
    return {
        call: call,
        params: call.params,
        current: here ? here.name : "",
        given: names.filter(n => n.name !== "").map(n => n.name),
    }
}

// How a parameter is passed and what it defaults to: "named · default auto".
function usage(param) {
    const how = param.positional && !param.named ? "positional" : "named"
    if (param.required)
        return how + " · required"
    return how + (param.default !== null && param.default !== undefined ? " · default " + param.default : "")
}
