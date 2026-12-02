// Run: `typst compile --root packages/typstuff packages/typstuff/tests/test.typ /dev/null --format pdf`
// Compiles only if every assertion holds.
#import "../lib.typ": wordmark, palette, icon

#set text(font: "New Computer Modern", weight: "bold", size: 100pt)

#context {
  let plain = measure("typstuff").width
  let close(a, b) = calc.abs((a - b) / 1pt) < 0.01
  // The rules sit outside the flow, so only the two kerns change the width.
  assert(close(measure(wordmark()).width, plain - 3pt - 8pt), message: "wordmark is the plain word less ty-kern and tu-kern")
  assert(close(measure(wordmark(tu-kern: 0em)).width, plain - 3pt), message: "ty-kern adds to the font's own t–y kern")
  assert(close(measure(wordmark(ty-kern: 0em, tu-kern: 0em)).width, plain), message: "zero kerns set the plain word")
  assert(palette.keys() == ("light", "dark"))
  // The icon is exactly the square asked for, whatever the text size around it.
  for size in (16pt, 256pt) {
    let m = measure(icon(size: size))
    assert(close(m.width, size) and close(m.height, size), message: "icon is " + repr(size) + " square")
  }
}

#icon(theme: "light")
#icon(theme: "dark", size: 32pt)

// Both themes lay out.
#wordmark(theme: "light")
#wordmark(theme: "dark")
