# Increment C.5 evidence — I-010 OpenType shaping / SDF path

Frozen selected evidence for captions-side Increment C.5 (FreeType +
HarfBuzz OpenType shaping, deterministic glyph runs, and CPU/GPU
SDF/MSDF with stroke, blur, and shadow). Parent
`3700e257e9c14196654f0881d860d23673331506`. Aggregate SHA256
`53212fb2b0b2074314f4ef9c4c781ab50d12fd187c57f10777d99b9493c498ae`
(sha256 of sorted `digest  path\n` lines of sourceSha256).

This increment adds 13 new official tests in
`packages/studio_text_shaper/test/text/shaping/i010_opentype_shaping_test.dart`
(13 passed / 0 failed). `dart analyze packages/studio_text_shaper`
exits 0. Official 87-item counts, C.1–C.3, Increment C.4,
Increment 2.94 / 2.95, markers, and I-036 2.04 / 2.08 / 2.13 evidence
hashes are not mixed into this new-count and are not rewritten.

I-010 stays partial. Source-interval crop and MP4/preview burn-in stay
closed. Determinism is claimed only for the same inputs and the same
recorded engine/fonts, not for bit-identical GPU raster or lossless
arbitrary ASS effects. GPU verification ran on Mesa llvmpipe, not a
real device.
