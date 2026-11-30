# Increment C.5 reviews

These are corrections made while landing the OpenType / SDF path, not a
claim that I-010 is complete.

1. **HarfBuzz input must be a Unicode buffer.** Using `hb_buffer_add`
   in a loop tripped `assert_unicode` on this HarfBuzz 10.2. The engine
   now feeds each run with `hb_buffer_add_utf8` and rebases clusters to
   the original UTF-8 offsets.

2. **L2 reordering is run-granular.** HarfBuzz already emits an RTL run
   in visual order. Reversing glyphs inside that run would
   double-reverse Hebrew sequences. Paragraph L2 therefore reorders
   runs as blocks.

3. **The C.4 CJK fallback fixture covers U+4E2D, not U+4E00.** Official
   fallback assertions use 中 (`U+4E2D`).

4. **Stroke coverage expands outward.** The SDF coverage function is
   `1` when `dist < width` (`0` = fill, `strokePx` = outside expansion).
   The first formula contracted the fill instead of drawing an outline.

5. **Sharpness is measured against a bilinear bitmap upscale, not
   nearest-neighbor.** A nearest-neighbor upscale is jagged and scores
   a high neighbor-difference contrast; the official test expects the
   SDF/MSDF large-size sample to keep a thinner antialiased edge than a
   bilinear upscale of the same small bitmap.

6. **GPU verification is Mesa llvmpipe.** The GLES path ran on this
   Linux box with `GL_RENDERER=llvmpipe`. That is a software GLES
   implementation. CPU vs GPU comparison uses a mean-absolute-error
   tolerance and does not claim bit-identical rasters across GPUs or
   real-device acceptance.

Increment C.4 / 2.94 / 2.95 frozen admissions, C.1–C.3 hashes, and
closed I-010 crop / burn-in work were not rewritten during these fixes.
