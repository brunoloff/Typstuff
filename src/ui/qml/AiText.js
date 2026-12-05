.pragma library

// The assistant's answers to AI requests are Typst markup (docs/ai.md); the dock shows them as
// Markdown, which Qt's text can draw: Typst's strong (*x*) and emphasis (_x_) become Markdown's,
// a numbered item ("+ ") a "1. ", and a heading ("= ") strong text. Raw text, lists, escapes and
// math (as written) read the same in both. A LaTeX file's answers are LaTeX (latexMarkdown).
function markdown(typst, language = "typst") {
    if (language === "latex")
        return latexMarkdown(typst)
    return typst.split("\n").map(line => {
        const heading = /^\s*=+\s+(.*)$/.exec(line)
        if (heading)
            return "**" + heading[1] + "**"
        return inline(line.replace(/^(\s*)\+ /, "$11. "))
    }).join("\n")
}

// Strong and emphasis along a line, outside raw text and math, and not after a backslash.
function inline(line) {
    let out = "", i = 0
    while (i < line.length) {
        const c = line[i]
        if (c === "\\") {
            out += line.substr(i, 2)
            i += 2
        } else if (c === "`" || c === "$") {
            const end = line.indexOf(c, i + 1)
            const to = end < 0 ? line.length : end + 1
            out += line.slice(i, to)
            i = to
        } else {
            out += c === "*" ? "**" : c === "_" && wordEdge(line, i) ? "*" : c
            ++i
        }
    }
    return out
}

// Whether an underscore starts or ends emphasis: not inside a word (snake_case).
function wordEdge(line, i) {
    const word = /[A-Za-z0-9]/
    return !(word.test(line[i - 1] || "") && word.test(line[i + 1] || ""))
}

// LaTeX's answers as Markdown: \textbf{x} strong, \emph{x} and \textit{x} emphasis, \texttt{x}
// code, a list's \item a "- " (an enumerate's "1. "), its \begin and \end lines gone, a heading
// strong text, \\ a new line, `~` a space and an escaped character itself. Math stays as written.
function latexMarkdown(latex) {
    let numbered = false
    const lines = []
    for (const line of latex.split("\n")) {
        const list = /^\s*\\(begin|end)\{(itemize|enumerate|description)\}\s*$/.exec(line)
        if (list) {
            numbered = list[1] === "begin" && list[2] === "enumerate"
            continue
        }
        const heading = /^\s*\\(?:sub)*section\*?\{(.*)\}\s*$/.exec(line)
        const item = line.replace(/^(\s*)\\item(?:\[[^\]]*\])?\s*/, numbered ? "$11. " : "$1- ")
        lines.push(heading ? "**" + heading[1] + "**" : item)
    }
    return lines.join("\n")
        .replace(/\\textbf\{([^{}]*)\}/g, "**$1**")
        .replace(/\\(?:emph|textit)\{([^{}]*)\}/g, "*$1*")
        .replace(/\\texttt\{([^{}]*)\}/g, "`$1`")
        .replace(/\\\\(\s*)/g, "\n")
        .replace(/(^|[^\\])~/g, "$1 ")
        .replace(/\\([%#&_${}])/g, "$1")
}
