# typstuff

The typstuff wordmark, typeset by Typst: "typstuff" in New Computer Modern Bold,
an overline over *typst* and an underline under *stuff*. The two meet on the shared "st".

```typst
#import "@local/typstuff:0.1.0": wordmark
#wordmark()                 // at the current text size
#wordmark(theme: "dark")    // light letters, lighter blue rules
```

`wordmark` takes `theme` (`"light"` or `"dark"`), `fill` and `rule` colours (default
from the theme), `thickness`, `gap` (rule to letters), and `ty-kern` and `tu-kern`
(how much to close up the pairs after a "t", which the font leaves too open).

`icon` draws the app icon: "ts", centred on its ink, on a rounded tile. (Not a lone
"t": Typst's brand guidelines rule out using the Typst "t" as a project's logo.)

```typst
#icon()                          // 256pt square
#icon(theme: "dark", size: 32pt) // the tile on ink
```

## Install locally

Link this folder into Typst's local package directory:

```sh
mkdir -p ~/.local/share/typst/packages/local/typstuff
ln -s "$PWD/packages/typstuff" ~/.local/share/typst/packages/local/typstuff/0.1.0
```

## Logo files and tests

```sh
typst compile --root packages/typstuff packages/typstuff/examples/wordmark.typ typstuff.svg
typst compile --root packages/typstuff --input theme=dark packages/typstuff/examples/wordmark.typ typstuff-dark.svg
typst compile --root packages/typstuff packages/typstuff/tests/test.typ /dev/null --format pdf
```

The app's icons in `deploy/icons/` come from `examples/icon.typ`: the SVGs as is, and
each N-pixel PNG with `--ppi` set to N × 72 / 256:

```sh
typst compile --root packages/typstuff packages/typstuff/examples/icon.typ deploy/icons/peertype.svg
for s in 16 22 24 32 48 64 128 256 512; do
  typst compile --root packages/typstuff --ppi "$(echo "$s * 72 / 256" | bc -l)" \
    packages/typstuff/examples/icon.typ "deploy/icons/peertype-$s.png"
done
```
