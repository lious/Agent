# FreeType / HarfBuzz / FriBidi notice (I-010 Increment C.6, wasm32)

This is an honest SBOM/license note for the Web/WASM backend landed in
Increment C.6. It is **not** a claim that s7b has been officialized or
that these licenses were already admitted. s7b remains a candidate
chapter only. `LICENSE.core` is not modified.

Unlike the C.5 Linux backend, which dynamically links the system
shared libraries, the wasm32 module **statically** compiles pinned
upstream releases into `studio_text_shaper.wasm`. The wasm binary and
the fetched tarballs are build outputs; they are not committed. The
official relink / rebuild path is
`native/studio_text_shaper/wasm/build.sh` together with the pinned
archives in `native/studio_text_shaper/wasm/pinned-sources.txt`.

## Recorded versions on the Linux verification box

| Component | Recorded engine version | Pinned upstream archive | SHA-256 | License (as used here) |
| --- | --- | --- | --- | --- |
| FreeType | 2.13.3 | `freetype-2.13.3.tar.xz` | `0550350666d427c74daeb85d5ac7bb353acba5f76956395995311a9c6f063289` | FTL (BSD-style). FreeType is dual-licensed FTL or GPLv2; this integration uses the FTL terms. Built with zlib/bzip2/png/brotli/HarfBuzz disabled. |
| HarfBuzz | 10.2.0 | `harfbuzz-10.2.0.tar.xz` | `620e3468faec2ea8685d32c46a58469b850ef63040b3565cde05959825b48227` | MIT. Unity `harfbuzz.cc` plus `hb-ft.cc` (FreeType font functions). |
| FriBidi | 1.0.16 | `fribidi-1.0.16.tar.xz` | `1b1cde5b235d40479e91be2f0e88a309e3214c8ab470ec8a2744d82a5a9ea05c` | LGPL-2.1-or-later, **statically linked into the wasm module**. Corresponding source is the pinned tarball. The relink path is `build.sh`. Notices and the corresponding source must be retained for redistribution of the wasm binary. This is not a RelinkKit product surface and is not s7b admission. |

Toolchain used to compile the module on this box: Emscripten 3.1.69
(`emcc` from Debian `emscripten 3.1.69+dfsg-3`), target
`wasm32-unknown-emscripten`. CMake 3.x and Meson 1.7 are used only to
build the static libraries. The official tests also need Node to load
the generated JS glue.

`engineId` on a shaped WASM result is of the form
`freetype/2.13.3 harfbuzz/10.2.0 fribidi/1.0.16 wasm32`. A later
isolated-replay box that rebuilds with different pinned versions will
produce a different `studio.glyphRun.v2` hash; that is expected and is
part of the determinism bound. The `wasm32` tag also means the hash is
not required to match the Linux C.5 `.so` path.

Upstream license texts are not copied into `LICENSE.core`. Official
license files remain those of the pinned upstream archives (and, when
present on the box, the corresponding system package copyright files
for the same versions):

- FreeType FTL: `docs/FTL.TXT` inside `freetype-2.13.3.tar.xz`, or `/usr/share/doc/libfreetype6/copyright`
- HarfBuzz MIT: `COPYING` inside `harfbuzz-10.2.0.tar.xz`, or `/usr/share/doc/libharfbuzz0b/copyright`
- FriBidi LGPL-2.1: `COPYING` inside `fribidi-1.0.16.tar.xz`, or `/usr/share/doc/libfribidi0/copyright`

Emscripten itself is MIT-licensed and emits JS glue plus a wasm
module; its runtime is part of the generated `studio_text_shaper.js`,
which is a build artifact and is not committed.

## Fixture fonts

C.6 reuses the existing C.4 / C.5 fixtures (`liga_bidi.ttf` is CC0
1.0). Those fixture files and their LICENSE files are not rewritten.
