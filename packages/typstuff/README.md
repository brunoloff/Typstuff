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

## Tests

```sh
typst compile --root packages/typstuff packages/typstuff/tests/test.typ /dev/null --format pdf
```

## Logo and icon files

The logos in `deploy/logo/` come from `examples/wordmark.typ`, on a transparent page:
`typstuff` for light backgrounds and `typstuff-dark` for dark ones, each as SVG and as a
PNG at 144 ppi. Leave out `--input background=none` to set them on the theme's paper.

```sh
for theme in light dark; do
  name=typstuff; [ "$theme" = dark ] && name=typstuff-dark
  for ext in svg png; do
    typst compile --root packages/typstuff --input theme=$theme --input background=none --ppi 144 \
      packages/typstuff/examples/wordmark.typ "deploy/logo/$name.$ext"
  done
done
```

The icons in `deploy/icons/` come from `examples/icon.typ`: `typstuff` on the light tile
(the one the app uses) and `typstuff-dark` on the dark tile, each as SVG and as N-pixel
PNGs, with `--ppi` set to N × 72 / 256:

```sh
for theme in light dark; do
  name=typstuff; [ "$theme" = dark ] && name=typstuff-dark
  typst compile --root packages/typstuff --input theme=$theme \
    packages/typstuff/examples/icon.typ "deploy/icons/$name.svg"
  for s in 16 22 24 32 48 64 128 256 512; do
    typst compile --root packages/typstuff --input theme=$theme --ppi "$(echo "$s * 72 / 256" | bc -l)" \
      packages/typstuff/examples/icon.typ "deploy/icons/$name-$s.png"
  done
done
```
