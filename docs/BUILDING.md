# Building typstuff

These steps start from a clean checkout. The build downloads its dependencies at pinned versions.

## What you install yourself

CMake 3.25 or newer, Ninja, Git, a C++20 compiler, pkg-config, Meson, Python 3, rustup, OpenSSL
and the development files below.

On Arch Linux or Manjaro:

```sh
sudo pacman -S --needed base-devel cmake ninja git pkgconf meson python rustup glib2 openssl \
  gnutls nettle argon2 fmt gtest hunspell hunspell-en_us
```

On Ubuntu 24.04:

```sh
sudo apt-get install build-essential cmake ninja-build git pkg-config meson python3-venv \
  libglib2.0-dev libssl-dev libgnutls28-dev nettle-dev libargon2-dev libfmt-dev libgtest-dev \
  libgmock-dev libgl1-mesa-dev libegl1 libxkbcommon-dev libvulkan-dev libfontconfig1 libfreetype6 \
  libhunspell-dev hunspell-en-us
```

Hunspell (found with pkg-config) is optional: without it the app builds the same and spell
checking is off (`-DTYPSTUFF_SPELLING=OFF` leaves it out even when installed). The app looks for
dictionaries (`xx_YY.aff` and `.dic`) beside itself in `../share/hunspell` (the AppImage carries
en_US there) and in `/usr/share/hunspell` and `/usr/share/myspell`; install others (such as
`hunspell-de` or `hunspell-fr`) for documents in those languages.

LaTeX's engine (PhiTeX, the `third_party/phitex` submodule: `git submodule update --init`) is built
in with `-DTYPSTUFF_LATEX=ON`. It is off by default: the default build is Typst only and MIT, and
a binary built with it is AGPL-3.0 as a whole (PhiTeX's licence, `LICENSE-AGPL-3.0`); the
release is that build. It adds about two minutes and 1.8 GB of peak memory to a cold build. At
run time LaTeX uses TeX Live (`tex` on `PATH`, through kpathsea, or the folder chosen in
Settings → LaTeX), the recommended setup; without TeX Live, and with Shelf's downloads allowed
there, it fetches the packages a document needs from Shelf (PhiTeX's TeX Live in packs) and keeps
them. PhiTeX makes its own
formats (no `fmtutil` needed) and keeps them in the data folder's `latex/`.

## Linux

```sh
tools/setup.sh
cmake --workflow --preset deps
cmake --workflow --preset linux
build/linux/bin/typstuff
```

- `tools/setup.sh` installs Rust 1.96.1 (with clippy and rustfmt) and, using aqtinstall, Qt 6.11.2
  into `~/Qt`.
- The `deps` preset downloads p2p-discovery-connect at the commit in `cmake/P2pdcSource.cmake`
  and builds its dependencies and Yrs into `build/prefix-linux`. Run it again when `deps/` or that
  commit changes.
- A build is a development build unless configured with `-DTYPSTUFF_RELEASE_BUILD=ON`, as the
  release workflow does: development builds have bug reports on by default
  ([bug-reports.md](bug-reports.md)). Each build records the commit it was built from.
- The `linux` preset builds the Typst engine with Cargo (into `engine/target`, shared by every
  build folder: it is large), the app, and runs the tests.
- The `release` preset is the build the release workflow makes: the `linux` preset with LaTeX's
  engine and `TYPSTUFF_RELEASE_BUILD`, in `build/release`. `deploy/linux/package.sh release`
  makes the AppImage from it, with the licences in `share/doc/typstuff`.

To keep the computer responsive, limit the work done at once:

```sh
export CMAKE_BUILD_PARALLEL_LEVEL=2
```

## The Typst engine alone

```sh
cd engine
cargo test
cargo clippy --all-targets -- -D warnings
cargo fmt --check
```

## Working on p2p-discovery-connect at the same time

```sh
cmake --preset linux -DFETCHCONTENT_SOURCE_DIR_P2PDC=/path/to/p2pdc
```
