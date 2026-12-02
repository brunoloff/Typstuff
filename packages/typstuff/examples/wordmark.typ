// Exports the logo: `typst compile --root packages/typstuff packages/typstuff/examples/wordmark.typ`
// Add `--input theme=dark` for the version on a dark ground.
#import "../lib.typ": logo, wordmark

#let theme = sys.inputs.at("theme", default: "light")
#show: logo.with(theme: theme)
#wordmark(theme: theme)
