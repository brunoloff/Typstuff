.pragma library

// The commands of the palette (Ctrl+K), with their keys: also the Keyboard shortcuts list's
// (Shortcuts.js), so that the two say the same.
const commands = [
    { text: "Save and push", icon: "cloudUpload", action: "push", keys: "Ctrl+S" },
    { text: "Share…", icon: "share", action: "share" },
    { text: "Show history", icon: "history", action: "history", keys: "Ctrl+Shift+H" },
    { text: "Show history of this file", icon: "history", action: "historyFile" },
    { text: "Next layout: side by side, one side at a time, separate windows", icon: "files", action: "next-layout", keys: "Ctrl+\\" },
    { text: "Switch sides: type on the pages or in the source", icon: "currentLocation", action: "reveal", keys: "Ctrl+Enter" },
    { text: "Bullet list", icon: "list", action: "format-bullet", keys: "Ctrl+Shift+8" },
    { text: "Numbered list", icon: "listNumbers", action: "format-numbered", keys: "Ctrl+Shift+7" },
    { text: "Heading 1", icon: "h1", action: "format-heading1", keys: "Ctrl+Alt+1" },
    { text: "Heading 2", icon: "h2", action: "format-heading2", keys: "Ctrl+Alt+2" },
    { text: "Heading 3", icon: "h3", action: "format-heading3", keys: "Ctrl+Alt+3" },
    { text: "Body text (no heading or list)", icon: "pilcrow", action: "format-paragraph", keys: "Ctrl+Alt+0" },
    { text: "Single page: the pages one at a time (slides)", icon: "file", action: "single-page" },
    { text: "Continuous pages", icon: "files", action: "continuous-pages" },
    { text: "Zoom in", icon: "zoomIn", action: "zoom-in", keys: "Ctrl++" },
    { text: "Zoom out", icon: "zoomOut", action: "zoom-out", keys: "Ctrl+-" },
    { text: "Zoom: actual size", icon: "zoomReset", action: "zoom-reset", keys: "Ctrl+0" },
    { text: "Layout: source and pages side by side", icon: "files", action: "layout-split" },
    { text: "Layout: one side at a time", icon: "files", action: "layout-one" },
    { text: "Layout: pages in a separate window", icon: "files", action: "layout-windows" },
    { text: "Dock: the step around this one", icon: "chevronUp", action: "dock-out", keys: "Alt+Shift+Up" },
    { text: "Dock: the step inside this one", icon: "chevronDown", action: "dock-in", keys: "Alt+Shift+Down" },
    { text: "Toggle author colours in margin", icon: "palette", action: "margin" },
    { text: "Find in the file", icon: "search", action: "find", keys: "Ctrl+F" },
    { text: "Replace in the file", icon: "pencil", action: "replace", keys: "Ctrl+H" },
    { text: "Search the project", icon: "search", action: "search", keys: "Ctrl+Shift+F" },
    { text: "Export PDF…", icon: "fileTypePdf", action: "pdf", keys: "Ctrl+E" },
    { text: "New file", icon: "filePlus", action: "new" },
    { text: "Open project…", icon: "folderOpen", action: "open", keys: "Ctrl+O" },
    { text: "Settings", icon: "settings", action: "settings", keys: "Ctrl+," }
]

// The palette's results in order: places (headings, labels, files), inserts, commands; the
// inserts first when one is named by the query, whole or a word's start ("proof", "equat").
function ranked(query, places, inserts, commands) {
    const named = query !== "" && inserts.some(i => i.text.toLowerCase().split(/[^A-Za-z\u00C0-\uFFFF]+/).some(w => w.startsWith(query)))
    return named ? inserts.concat(places, commands) : places.concat(inserts, commands)
}
