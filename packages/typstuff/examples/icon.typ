// Exports the app icon on a transparent page, 256 × 256 pt:
// `typst compile --root packages/typstuff packages/typstuff/examples/icon.typ icon.svg`
// For an N-pixel PNG, add `--ppi` N × 72 / 256 (e.g. 72 for 256 px).
// Add `--input theme=dark` for the tile on ink.
#import "../lib.typ": icon

#set page(width: 256pt, height: 256pt, margin: 0pt, fill: none)
#icon(theme: sys.inputs.at("theme", default: "light"))
