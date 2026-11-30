# ADR C.5 — Official I-010 FreeType/HarfBuzz OpenType shaping and SDF path

## Status

Accepted for captions-side Increment C.5 as the OpenType shaping / SDF slice that s4 / s6 and I-010 still left closed after Increment C.4. This identifier continues the I-010 C.x series and does not occupy a published mainline 2.xx or 4.xx number. Frozen Increment C.4 / 2.94 / 2.95 tests and evidence hashes are not rewritten. I-005 and I-010 remain partial. This increment does not mark I-010 complete, does not open source-interval crop or MP4/preview burn-in, does not open I-004 Asset attach, and does not claim lossless roundtrip of arbitrary ASS effects. Official InversePatch `kind` stays `restoreSnapshot`. No paid API is called. `tools/acceptance/run_task.py` I-010 routing is not changed.

## Context

s4 requires `fontRef/hash`, style fields (fill, stroke, shadow, size, line height, tracking, alignment, layout box), glyph runs first, licensed fallback with a report, captions that dodge `safeArea`, and `TextNode(cueId/glyphRunHash)`. s6 requires preview and export to compile the same semantic graph, forbids assembling `drawtext` at export, and requires shared glyph results and font hashes. C.4 landed a bounded cmap + metrics shaper plus CPU scanline rasterization; it reported GSUB/GPOS and complex scripts but did not execute them, and it did not vendor FreeType or HarfBuzz.

Industry roles stay distinct: FreeType owns font load, Bezier outlines, composite glyphs, curve flattening, and raster work; HarfBuzz owns OpenType shaping (GSUB/GPOS, ligatures, marks). Bidirectional run itemization in this slice uses FriBidi and feeds directional runs to HarfBuzz; L2 reordering is applied at run granularity. Color-font forms named in the plan are COLR, sbix/CBDT, and SVG only. GPU SDF/MSDF exists so glyphs stay sharp at arbitrary sizes; stroke, blur, and shadow are derived from the same distance field.

s7b lists FreeType/HarfBuzz as SBOM candidates. That chapter is not landed evidence and is not cited as an admission that those licenses were already accepted.

## Decision

The official OpenType entry path is `OpenTypeTextShaper` in `packages/studio_text_shaper`, backed by `native/studio_text_shaper` (`libstudio_text_shaper.so`) dynamically linked to the system FreeType, HarfBuzz, and FriBidi libraries.

- GSUB/GPOS, ligatures, kern, marks, and bidirectional reordering are executed, not merely reported. `ligatureApplied` / `bidiReordered` record whether a substitution or reorder actually happened; `gsubExecuted` / `gposExecuted` record that HarfBuzz ran those lookups when the tables are present.
- `glyphRunHash` uses `studio.glyphRun.v2` and includes the recorded engine versions plus script/language/direction. Determinism is claimed only for the same text, style, font bytes, script/language/direction, and the same recorded engine. It is not a claim of bit-identical GPU raster or lossless ASS effects.
- Missing glyphs still take only licensed fallback faces and are reported. A platform system-font default remains `SYSTEM_FONT_DEFAULT_FORBIDDEN`. Preview and export still share `TextNode(cueId, glyphRunHash)`. FFmpeg `drawtext` remains `FFMPEG_DRAWTEXT_FORBIDDEN`.
- CPU SDF/MSDF is the official reference. The GLES2 shader contract is exercised on this Linux box through Mesa llvmpipe. That is a software GLES path, not real-device acceptance. If no GPU context exists, tests must skip honestly.
- License and SBOM notes are recorded in `docs/implementation/third-party/freetype-harfbuzz-fribidi.md`. `LICENSE.core` is not modified. FriBidi is used only as a dynamically linked LGPL-2.1-or-later dependency.

The executable contract is `docs/addenda/i010-opentype-shaping-v1.md`. Original planning snapshots are not rewritten.

## Consequences

I-010 stays partial because source-interval crop and MP4/preview burn-in stay closed, color-font tables are detected but not drawn, Web has the same Dart contract but not a WASM engine in this slice, lossless ASS effects are not claimed, and hard dependency I-005 stays partial. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. Frozen Increment C.4 / 2.94 / 2.95 evidence hashes are not rewritten.

## Evidence

`docs/implementation/evidence/i010-opentype-shaping/`.

## Follow-up

Do not mark I-010 complete. Do not open source-interval crop, MP4/preview burn-in, or I-004 attach. Do not rewrite Increment 2.94 / 2.95 / C.4 admissions. A later slice may add a Web/WASM engine, color-font drawing, or a hardware-GPU profile without inventing new product-line names. I-005 remains a hard dependency.
