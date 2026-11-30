# FreeType / HarfBuzz / FriBidi notice (I-010 Increment C.5)

This is an honest SBOM/license note for the native backend landed in
Increment C.5. It is **not** a claim that s7b has been officialized or
that these licenses were already admitted. s7b remains a candidate
chapter only. `LICENSE.core` is not modified.

The implementation dynamically links the Linux system libraries; this
slice does not vendor FreeType, HarfBuzz, or FriBidi sources into the
tree and does not statically pack them into a single archive.

## Recorded versions on the Linux verification box

| Component | Recorded engine version | Debian package on this box | License (as used here) |
| --- | --- | --- | --- |
| FreeType | 2.13.3 | `libfreetype6` / `libfreetype-dev` `2.13.3+dfsg-1+deb13u2` | FTL (BSD-style). FreeType is dual-licensed FTL or GPLv2; this integration uses the system shared library under the FTL terms. |
| HarfBuzz | 10.2.0 | `libharfbuzz0b` / `libharfbuzz-dev` `10.2.0-1+deb13u1` | MIT |
| FriBidi | 1.0.16 | `libfribidi0` / `libfribidi-dev` `1.0.16-1` | LGPL-2.1-or-later, **dynamically linked only**. Notices and the system shared library must be retained for redistribution. This is not a static link and not a RelinkKit. |

`engineId` on a shaped result is of the form
`freetype/2.13.3 harfbuzz/10.2.0 fribidi/1.0.16`. A later isolated-replay
box with different package versions will produce a different
`studio.glyphRun.v2` hash; that is expected and is part of the
determinism bound.

EGL/GLES for the optional GPU SDF path uses the system Mesa stack
(`libegl1`, `libgles2`, Mesa 25.0.7 on this box). The verification
renderer was `llvmpipe (LLVM 19.1.7, 256 bits)`. That is a software
GLES implementation, not a hardware-GPU or real-device admission.

Upstream license texts are not copied into `LICENSE.core`. Official
license files remain those of the system packages:

- FreeType FTL: `/usr/share/doc/libfreetype6/copyright`
- HarfBuzz MIT: `/usr/share/doc/libharfbuzz0b/copyright`
- FriBidi LGPL-2.1: `/usr/share/doc/libfribidi0/copyright`

## Fixture fonts

`packages/studio_text_shaper/test/fixtures/liga_bidi.ttf` is an original
geometric test face authored for this slice (CC0 1.0; see
`liga_bidi.LICENSE`). Existing C.4 fixtures and their LICENSE file are
not rewritten.
