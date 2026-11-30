# Increment C.4 reviews

These are corrections made while landing the shared shaper, not a
claim that I-010 is complete.

1. **cmap format 4 idDelta is a uint16 modular delta.** Packing
   `(startGid - startCode)` with a signed int16 failed when the
   modular value was greater than 32767. The generator now writes
   that field as uint16.

2. **A 0-contour glyph may be only a 10-byte header.** Space glyphs
   in the original fixtures had `numberOfContours = 0` and no
   instruction or endPts bytes. The loader now treats that as an
   empty outline instead of requiring instruction length bytes.

3. **Ink bounds are not the baseline alone.** Layout is y-down canvas
   pixels. Ink uses the face ascent and descent around the baseline
   so the safeArea check covers glyph ink, not only the pen line.

Increment 2.94 / 2.95 frozen admissions, C.1–C.3 hashes, and closed
I-010 crop / burn-in work were not rewritten during these fixes.
