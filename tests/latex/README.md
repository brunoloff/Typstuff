# The LaTeX corpus

Small documents shaped as real ones, for the tests of LaTeX's syntax (`engine/tests/latex_corpus.rs`,
`tests/language_test.cpp`) and, later, of compiling and previewing them (phases 4 and 12 of
`docs/latex-plan.md`). Each folder is a project; its `main.tex` is the document.

| Folder | What it has |
|---|---|
| `article` | biblatex with biber, `\cite` and its kin, cleveref, hyperref, a figure and a table, babel (British English) |
| `beamer` | a beamer deck: sections, frames titled both ways, overlays, `fragile` |
| `thesis` | a book split into `\include`d chapters and an `\input` front matter |
| `verbatim` | `verbatim`, `lstlisting`, `\verb`, `\lstinline` |
| `minted` | `minted` and `\mintinline` (needs `-shell-escape` and Pygments to compile) |
| `makeatletter` | `\makeatletter` in the preamble, and a package of its own with `@` macros |
| `math` | math in every delimiter: `$`, `$$`, `\(\)`, `\[\]`, `equation`, `align`, `gather`, `multline` |
| `xelatex` | XeLaTeX with fontspec and polyglossia (German), `% !TEX program = xelatex` |

All but `minted` compile with TeX Live 2026: `latexmk -pdf main.tex` (`-xelatex` for `xelatex`, where
TeX Live has made the `xelatex` format).
