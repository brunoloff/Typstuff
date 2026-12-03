.pragma library

// Going through the compile's errors and warnings (F8, Shift+F8, the status bar's message): in
// reading order, by file and then by place in it.

// Whether a path is a file of a package ("@preview/name:1.0.0/lib.typ"): not the project's, so
// never opened (the engine places what it can of their diagnostics at the project's call).
function inPackage(path) {
    return /^@[^/]+\/[^/:]+:[^/]+\//.test(path)
}

// The diagnostics that point somewhere, in reading order.
function ordered(diagnostics) {
    return diagnostics.filter(d => d.path !== "").sort((a, b) => a.path < b.path ? -1 : a.path > b.path ? 1 : a.start - b.start)
}

// The one after (direction 1) or before (-1) the place {path, position}, round the ends; null
// when there is none. Only those in the project's files: F8 never goes into a package.
function next(diagnostics, path, position, direction) {
    const all = ordered(diagnostics).filter(d => !inPackage(d.path))
    if (all.length === 0)
        return null
    const after = d => d.path > path || d.path === path && d.start > position
    const before = d => d.path < path || d.path === path && d.start < position
    if (direction > 0)
        return all.find(after) || all[0]
    const earlier = all.filter(before)
    return earlier.length > 0 ? earlier[earlier.length - 1] : all[all.length - 1]
}

// The one the status bar names: the first error, else the first warning; null when none.
function first(diagnostics) {
    const all = ordered(diagnostics)
    return all.find(d => d.error) || all[0] || null
}
