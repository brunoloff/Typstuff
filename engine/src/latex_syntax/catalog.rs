//! The commands and environments the editor offers before a document defines any: LaTeX's own
//! and the common packages' (amsmath, graphicx, hyperref, biblatex, beamer). Arguments are
//! snippets: `${name}` is a place to type, the first one where the cursor goes.

/// A command: its name (with its backslash), what completing it writes, a line saying what it
/// does, and whether it is for math only.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Command {
    pub name: &'static str,
    pub apply: &'static str,
    pub detail: &'static str,
    pub math: bool,
}

/// An environment: its name, a line saying what it is, whether its body is math, and what a
/// line of its body starts with (`\item `).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Environment {
    pub name: &'static str,
    pub detail: &'static str,
    pub math: bool,
    pub line: &'static str,
}

const fn text(name: &'static str, apply: &'static str, detail: &'static str) -> Command {
    Command {
        name,
        apply,
        detail,
        math: false,
    }
}

const fn math(name: &'static str, apply: &'static str, detail: &'static str) -> Command {
    Command {
        name,
        apply,
        detail,
        math: true,
    }
}

pub const COMMANDS: &[Command] = &[
    text("\\part", "\\part{${title}}", "A part"),
    text("\\chapter", "\\chapter{${title}}", "A chapter"),
    text("\\section", "\\section{${title}}", "A section"),
    text("\\subsection", "\\subsection{${title}}", "A subsection"),
    text(
        "\\subsubsection",
        "\\subsubsection{${title}}",
        "A subsubsection",
    ),
    text(
        "\\paragraph",
        "\\paragraph{${title}}",
        "A paragraph's heading",
    ),
    text(
        "\\label",
        "\\label{${name}}",
        "Names this place for references",
    ),
    text("\\ref", "\\ref{${label}}", "A label's number"),
    text(
        "\\eqref",
        "\\eqref{${label}}",
        "An equation's number, in parentheses",
    ),
    text("\\pageref", "\\pageref{${label}}", "A label's page"),
    text(
        "\\autoref",
        "\\autoref{${label}}",
        "A label's kind and number (hyperref)",
    ),
    text(
        "\\cref",
        "\\cref{${label}}",
        "A label's kind and number (cleveref)",
    ),
    text("\\cite", "\\cite{${key}}", "A citation"),
    text(
        "\\textcite",
        "\\textcite{${key}}",
        "A citation in the text (biblatex)",
    ),
    text(
        "\\parencite",
        "\\parencite{${key}}",
        "A citation in parentheses (biblatex)",
    ),
    text("\\footnote", "\\footnote{${text}}", "A footnote"),
    text("\\emph", "\\emph{${text}}", "Emphasis"),
    text("\\textbf", "\\textbf{${text}}", "Bold"),
    text("\\textit", "\\textit{${text}}", "Italic"),
    text("\\texttt", "\\texttt{${text}}", "Monospace"),
    text("\\textsc", "\\textsc{${text}}", "Small capitals"),
    text("\\underline", "\\underline{${text}}", "Underlined"),
    text(
        "\\url",
        "\\url{${address}}",
        "A web address (url, hyperref)",
    ),
    text("\\href", "\\href{${address}}{${text}}", "A link (hyperref)"),
    text(
        "\\includegraphics",
        "\\includegraphics[width=${0.8}\\linewidth]{${file}}",
        "An image (graphicx)",
    ),
    text(
        "\\caption",
        "\\caption{${text}}",
        "A figure's or table's caption",
    ),
    text(
        "\\centering",
        "\\centering",
        "Centres what follows in its group",
    ),
    text("\\item", "\\item ", "An item of a list"),
    text(
        "\\begin",
        "\\begin{${environment}}",
        "Starts an environment",
    ),
    text("\\end", "\\end{${environment}}", "Ends an environment"),
    text("\\input", "\\input{${file}}", "Reads another file here"),
    text(
        "\\include",
        "\\include{${file}}",
        "Reads a chapter's file, on a new page",
    ),
    text(
        "\\usepackage",
        "\\usepackage{${package}}",
        "Loads a package",
    ),
    text(
        "\\documentclass",
        "\\documentclass{${article}}",
        "The document's class",
    ),
    text(
        "\\newcommand",
        "\\newcommand{\\${name}}{${definition}}",
        "Defines a command",
    ),
    text(
        "\\renewcommand",
        "\\renewcommand{\\${name}}{${definition}}",
        "Redefines a command",
    ),
    text(
        "\\newenvironment",
        "\\newenvironment{${name}}{${before}}{${after}}",
        "Defines an environment",
    ),
    text(
        "\\newtheorem",
        "\\newtheorem{${name}}{${Title}}",
        "Defines a theorem-like environment",
    ),
    text("\\title", "\\title{${title}}", "The document's title"),
    text("\\author", "\\author{${names}}", "The document's authors"),
    text("\\date", "\\date{${date}}", "The document's date"),
    text(
        "\\maketitle",
        "\\maketitle",
        "Sets the title, authors and date",
    ),
    text(
        "\\tableofcontents",
        "\\tableofcontents",
        "The table of contents",
    ),
    text("\\newpage", "\\newpage", "Starts a new page"),
    text(
        "\\clearpage",
        "\\clearpage",
        "Starts a new page after the figures waiting",
    ),
    text("\\noindent", "\\noindent", "No indent for this paragraph"),
    text("\\vspace", "\\vspace{${1em}}", "Vertical space"),
    text("\\hspace", "\\hspace{${1em}}", "Horizontal space"),
    text(
        "\\bibliography",
        "\\bibliography{${file}}",
        "The bibliography from a .bib file (BibTeX)",
    ),
    text(
        "\\bibliographystyle",
        "\\bibliographystyle{${plain}}",
        "The bibliography's style (BibTeX)",
    ),
    text(
        "\\addbibresource",
        "\\addbibresource{${file.bib}}",
        "A .bib file (biblatex)",
    ),
    text(
        "\\printbibliography",
        "\\printbibliography",
        "The bibliography (biblatex)",
    ),
    text("\\today", "\\today", "Today's date"),
    text("\\LaTeX", "\\LaTeX", "The LaTeX logo"),
    text(
        "\\frametitle",
        "\\frametitle{${title}}",
        "A frame's title (beamer)",
    ),
    text(
        "\\pause",
        "\\pause",
        "Shows what follows on the next overlay (beamer)",
    ),
    text("\\note", "\\note{${text}}", "A speaker's note (beamer)"),
    text("\\hline", "\\hline", "A rule across a table"),
    text("\\textwidth", "\\textwidth", "The text's width"),
    text("\\linewidth", "\\linewidth", "The line's width"),
    math(
        "\\frac",
        "\\frac{${numerator}}{${denominator}}",
        "A fraction",
    ),
    math("\\sqrt", "\\sqrt{${x}}", "A square root"),
    math("\\sum", "\\sum_{${i=1}}^{${n}}", "A sum"),
    math("\\prod", "\\prod_{${i=1}}^{${n}}", "A product"),
    math("\\int", "\\int_{${a}}^{${b}}", "An integral"),
    math("\\lim", "\\lim_{${x \\to 0}}", "A limit"),
    math(
        "\\binom",
        "\\binom{${n}}{${k}}",
        "A binomial coefficient (amsmath)",
    ),
    math("\\text", "\\text{${text}}", "Text in math (amsmath)"),
    math("\\mathbb", "\\mathbb{${R}}", "Blackboard bold (amssymb)"),
    math("\\mathcal", "\\mathcal{${A}}", "Calligraphic"),
    math("\\mathrm", "\\mathrm{${d}}", "Upright"),
    math("\\mathbf", "\\mathbf{${x}}", "Bold"),
    math(
        "\\operatorname",
        "\\operatorname{${name}}",
        "An operator's name (amsmath)",
    ),
    math(
        "\\left",
        "\\left(${x}\\right)",
        "Delimiters as tall as what they hold",
    ),
    math("\\hat", "\\hat{${x}}", "A hat accent"),
    math("\\bar", "\\bar{${x}}", "A bar accent"),
    math("\\vec", "\\vec{${x}}", "A vector arrow"),
    math("\\overline", "\\overline{${x}}", "A line over"),
    math("\\infty", "\\infty", "Infinity"),
    math("\\partial", "\\partial", "Partial derivative"),
    math("\\nabla", "\\nabla", "Nabla"),
    math("\\cdot", "\\cdot", "A centred dot"),
    math("\\cdots", "\\cdots", "Centred dots"),
    math("\\ldots", "\\ldots", "Dots"),
    math("\\times", "\\times", "Times"),
    math("\\leq", "\\leq", "Less than or equal"),
    math("\\geq", "\\geq", "Greater than or equal"),
    math("\\neq", "\\neq", "Not equal"),
    math("\\approx", "\\approx", "Approximately"),
    math("\\equiv", "\\equiv", "Equivalent"),
    math("\\in", "\\in", "Element of"),
    math("\\subseteq", "\\subseteq", "Subset or equal"),
    math("\\cup", "\\cup", "Union"),
    math("\\cap", "\\cap", "Intersection"),
    math("\\forall", "\\forall", "For all"),
    math("\\exists", "\\exists", "There exists"),
    math("\\to", "\\to", "An arrow to"),
    math("\\Rightarrow", "\\Rightarrow", "Implies"),
    math("\\iff", "\\iff", "If and only if"),
    math("\\quad", "\\quad", "A space"),
    math("\\log", "\\log", "Logarithm"),
    math("\\exp", "\\exp", "Exponential"),
    math("\\sin", "\\sin", "Sine"),
    math("\\cos", "\\cos", "Cosine"),
    math("\\alpha", "\\alpha", "α"),
    math("\\beta", "\\beta", "β"),
    math("\\gamma", "\\gamma", "γ"),
    math("\\delta", "\\delta", "δ"),
    math("\\epsilon", "\\epsilon", "ϵ"),
    math("\\varepsilon", "\\varepsilon", "ε"),
    math("\\theta", "\\theta", "θ"),
    math("\\lambda", "\\lambda", "λ"),
    math("\\mu", "\\mu", "μ"),
    math("\\pi", "\\pi", "π"),
    math("\\sigma", "\\sigma", "σ"),
    math("\\phi", "\\phi", "ϕ"),
    math("\\omega", "\\omega", "ω"),
    math("\\Gamma", "\\Gamma", "Γ"),
    math("\\Delta", "\\Delta", "Δ"),
    math("\\Sigma", "\\Sigma", "Σ"),
    math("\\Omega", "\\Omega", "Ω"),
];

const fn env(
    name: &'static str,
    detail: &'static str,
    math: bool,
    line: &'static str,
) -> Environment {
    Environment {
        name,
        detail,
        math,
        line,
    }
}

pub const ENVIRONMENTS: &[Environment] = &[
    env("itemize", "A list with bullets", false, "\\item "),
    env("enumerate", "A numbered list", false, "\\item "),
    env("description", "A list of terms", false, "\\item[${term}] "),
    env("figure", "A floating figure", false, ""),
    env("table", "A floating table", false, ""),
    env("tabular", "A table's rows and columns", false, ""),
    env("center", "Centred lines", false, ""),
    env("quote", "A quotation", false, ""),
    env("abstract", "The abstract", false, ""),
    env("verbatim", "Text as it is", false, ""),
    env("document", "The document's body", false, ""),
    env("equation", "A numbered equation", true, ""),
    env("equation*", "An equation (amsmath)", true, ""),
    env("align", "Aligned equations (amsmath)", true, ""),
    env(
        "align*",
        "Aligned equations, unnumbered (amsmath)",
        true,
        "",
    ),
    env("gather", "Centred equations (amsmath)", true, ""),
    env("multline", "An equation over lines (amsmath)", true, ""),
    env("cases", "Cases (amsmath)", true, ""),
    env("matrix", "A matrix (amsmath)", true, ""),
    env("pmatrix", "A matrix in parentheses (amsmath)", true, ""),
    env("bmatrix", "A matrix in brackets (amsmath)", true, ""),
    env(
        "theorem",
        "A theorem (where the document defines it)",
        false,
        "",
    ),
    env(
        "lemma",
        "A lemma (where the document defines it)",
        false,
        "",
    ),
    env(
        "definition",
        "A definition (where the document defines it)",
        false,
        "",
    ),
    env("proof", "A proof (amsthm)", false, ""),
    env("frame", "A slide (beamer)", false, ""),
    env("block", "A block on a slide (beamer)", false, ""),
    env("columns", "Columns on a slide (beamer)", false, ""),
    env("minipage", "A box of text", false, ""),
    env(
        "thebibliography",
        "A bibliography written by hand",
        false,
        "\\bibitem{${key}} ",
    ),
];

/// The environment of a name, when the catalog knows it.
pub fn environment(name: &str) -> Option<&'static Environment> {
    ENVIRONMENTS.iter().find(|e| e.name == name)
}
