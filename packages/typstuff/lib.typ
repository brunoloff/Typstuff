// typstuff: one word, read two ways.
// An overline spans "typst" and an underline spans "stuff"; they share "st".

#let palette = (
  light: (ink: rgb("#1C1B19"), paper: rgb("#F4F2EC"), accent: rgb("#2F5BEA")),
  dark: (ink: rgb("#F4F2EC"), paper: rgb("#1C1B19"), accent: rgb("#8FA8FF")),
)

#let _or(value, fallback) = if value == auto { fallback } else { value }

// The wordmark at the current text size.
// `ty-kern` and `tu-kern` close up the pairs after a "t", on top of the font's
// own kerning: New Computer Modern Bold leaves far more white there than
// between "p" and "s".
#let wordmark(
  theme: "light",
  fill: auto,
  rule: auto,
  thickness: 0.045em,
  gap: 0.13em,
  ty-kern: 0.03em,
  tu-kern: 0.08em,
) = {
  assert(
    theme in palette,
    message: "typstuff: theme must be one of " + palette.keys().join(", ") + ", got " + repr(theme),
  )
  let colors = palette.at(theme)
  let stroke = _or(rule, colors.accent) + thickness
  set text(font: "New Computer Modern", weight: "bold", fill: _or(fill, colors.ink))
  // The letters are one unstyled run, so they are set exactly like plain text;
  // each rule is a single stroke measured against them. With "bounds" the box
  // reaches the top of the "ff"; the overline sits `gap` above the taller "t".
  set text(top-edge: "bounds", bottom-edge: "baseline")
  context {
    // Splitting the word to insert a kern drops the font's kern for that pair,
    // so it is put back alongside the extra one.
    let font-kern(a, b) = measure(a).width + measure(b).width - measure(a + b).width
    let typ = [t#h(-ty-kern - font-kern("t", "y"))yp]
    let typst = [#typ;st]
    let word = [#typst#h(-tu-kern - font-kern("t", "u"))uff]
    let height = measure(word).height
    let t-height = measure("t").height
    let typ-width = measure(typ).width
    box({
      word
      place(top + left, dy: height - t-height - gap, line(length: measure(typst).width, stroke: stroke))
      place(top + left, dx: typ-width, dy: height + gap, line(length: measure(word).width - typ-width, stroke: stroke))
    })
  }
}

// The ink of "ts" in New Computer Modern Bold, in em from the "t"'s origin on the
// baseline, y up, from the font's outlines (Typst measures advances, not ink):
// the "t" spans 0.021–0.382 and rises to 0.635; the "s", set at `_ts-s-at`,
// spans 0.038–0.415 of its own; both dip to -0.006.
#let _ts-s-at = 0.425  // the t's 0.447 advance, closed up by 0.022
#let _ts-ink = (left: 0.021, right: _ts-s-at + 0.415, bottom: -0.006, top: 0.635)

// The app icon: "ts" centred on its ink, on a rounded tile, in a square `size`
// wide. The tile and letters scale with `size`.
#let icon(theme: "light", size: 256pt) = {
  assert(theme in palette, message: "typstuff: theme must be one of " + palette.keys().join(", ") + ", got " + repr(theme))
  let colors = palette.at(theme)
  let unit = size / 256
  // On a dark desktop the ink tile would vanish without a faint edge.
  let border = if theme == "dark" { colors.ink.transparentize(82%) + 3 * unit } else { none }
  let em = 196 * unit
  let x0 = size / 2 - (_ts-ink.left + _ts-ink.right) / 2 * em
  let baseline = size / 2 + (_ts-ink.bottom + _ts-ink.top) / 2 * em
  set text(font: "New Computer Modern", weight: "bold", size: em, fill: colors.ink, top-edge: "baseline", bottom-edge: "baseline")
  box(width: size, height: size, {
    place(center + horizon, rect(width: 224 * unit, height: 224 * unit, radius: 48 * unit, fill: colors.paper, stroke: border))
    place(top + left, dx: x0, dy: baseline, "t")
    place(top + left, dx: x0 + _ts-s-at * em, dy: baseline, "s")
  })
}

// A page holding only the wordmark, for exporting logo files: on the theme's
// paper, or with `background: false` on a transparent page.
#let logo(theme: "light", size: 96pt, background: true, body) = {
  set page(
    width: auto,
    height: auto,
    margin: (x: 0.3 * size, y: 0.35 * size),
    fill: if background { palette.at(theme).paper } else { none },
  )
  set text(size: size)
  body
}
