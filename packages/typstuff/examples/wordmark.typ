// Exports the logo: `typst compile --root packages/typstuff packages/typstuff/examples/wordmark.typ`
// Add `--input theme=dark` for the version on a dark ground, and
// `--input background=none` for a transparent page instead of the theme's paper.
#import "../lib.typ": logo, wordmark

#let theme = sys.inputs.at("theme", default: "light")
#show: logo.with(theme: theme, background: sys.inputs.at("background", default: "paper") != "none")
#wordmark(theme: theme)
