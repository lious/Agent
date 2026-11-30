I-010 / s4 / s6 shared text-shaping and glyph path (Increment C.4)
lives in `packages/studio_text_shaper` as `SharedTextShaper`,
`FontRegistry` / `LoadedFont`, `GlyphRasterizer`, and
`SharedTextGraph`.

This is a real shared glyph-run implementation, not a wrapper around
the Increment 2.94 CaptionSafeAreaAdmission or Increment 2.95
SystemFontLineBreakAdmission DEV-PURE bounds. Those admissions stay
untouched.

The library loads explicit fontRef / font-hash faces, produces glyph
runs, reports licensed fallback, dodges safeArea, and emits a
TextNode(cueId, glyphRunHash) used by both preview and export.
FFmpeg drawtext assembly is refused.

Font loading and rasterization own outlines, composite glyphs, and
curve flattening. This slice does not vendor FreeType or HarfBuzz and
does not claim deterministic OpenType or bidirectional shaping.
Color-font tables are reported as COLR, sbix, CBDT, or SVG.
`run_probe.py` and `run_qualification.py` are not opened.
Source-interval crop and MP4/preview burn-in stay closed. I-010 stays
partial.
