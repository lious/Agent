# ADR C.6 — Official I-010 Web/WASM OpenType shaping engine

## Status

Accepted for captions-side Increment C.6 as the Web/WASM engine slice that the C.5 ADR already recorded as follow-up. This identifier continues the I-010 C.x series and does not occupy a published mainline 2.xx or 4.xx number. Frozen Increment C.5 / C.4 / 2.94 / 2.95 tests and evidence hashes are not rewritten. I-005 and I-010 remain partial. This increment does not mark I-010 complete, does not open source-interval crop or MP4/preview burn-in, does not open I-004 Asset attach, does not implement color-font drawing, does not run real-device or hardware-GPU acceptance, and does not claim lossless roundtrip of arbitrary ASS effects. Official InversePatch `kind` stays `restoreSnapshot`. No paid API is called. `tools/acceptance/run_task.py` I-010 routing is not changed.

## Context

s4 requires `fontRef/hash`, style fields, glyph runs first, licensed fallback with a report, captions that dodge `safeArea`, and `TextNode(cueId/glyphRunHash)`. s6 requires preview and export to compile the same semantic graph, forbids assembling `drawtext` at export, and requires shared glyph results and font hashes. C.5 landed a Linux FreeType + HarfBuzz + FriBidi backend and a CPU/GLES SDF path, and recorded that Web had the same Dart contract but not a WASM engine in that slice.

Industry roles stay distinct: FreeType (or the equivalent WASM font stack) owns font load, Bezier outlines, composite glyphs, curve flattening, and raster work; HarfBuzz owns OpenType shaping (GSUB/GPOS, ligatures, marks). Bidirectional run itemization uses FriBidi. Color-font forms named in the plan are COLR, sbix/CBDT, and SVG only.

s7b lists FreeType/HarfBuzz as SBOM candidates. That chapter is not landed evidence and is not cited as an admission that those licenses were already accepted.

## Decision

The official Web/WASM entry path is `OpenTypeWasmEngine` (Dart VM / Node host) and `OpenTypeWasmEngineWeb` (dart2js / browser after host init) in `packages/studio_text_shaper`, backed by `native/studio_text_shaper/wasm` (`studio_text_shaper.wasm`). The wasm32 module statically compiles the same `studio_ot_shape` C contract with pinned FreeType 2.13.3, HarfBuzz 10.2.0, and FriBidi 1.0.16.

- GSUB/GPOS, ligatures, kern, marks, and bidirectional reordering are executed, not merely reported, on this wasm32 path.
- `glyphRunHash` still uses `studio.glyphRun.v2` and includes the recorded engine versions plus a `wasm32` backend tag. Determinism is claimed only for the same text, style, font bytes, script/language/direction, and the same recorded WASM/engine versions. It is not a claim of bit-identical raster across GPUs or of lossless ASS effects. The wasm hash is not required to equal the Linux `.so` hash, because the recorded `engineId` differs.
- Default `OpenTypeTextShaper` construction on the VM stays on the C.5 Linux native engine so existing callers are unchanged. Web callers, and official C.6 tests, inject or default to the wasm engine.
- Missing glyphs still take only licensed fallback faces and are reported. A platform system-font default remains `SYSTEM_FONT_DEFAULT_FORBIDDEN`. Preview and export still share `TextNode(cueId, glyphRunHash)`. FFmpeg `drawtext` remains `FFMPEG_DRAWTEXT_FORBIDDEN`.
- Color-font tables stay detected as COLR / sbix / CBDT / SVG only and are not drawn. CPU SDF/MSDF from C.5 remains the official sharp-glyph reference; this slice does not add a WebGPU or hardware-GPU profile.
- Official tests on this Linux box compile the wasm module and exercise it through the Node host that loads the same JS+wasm a browser would load. A headed browser is not run and is not claimed. `ENGINE_BACKEND_UNAVAILABLE` is raised if the module cannot be built or loaded; the path must not silently fall back to the Linux `.so` or to C.4.
- License and SBOM notes are recorded in `docs/implementation/third-party/freetype-harfbuzz-fribidi-wasm.md`. `LICENSE.core` is not modified. FriBidi is statically linked into the wasm module under LGPL-2.1-or-later; the relink path is `native/studio_text_shaper/wasm/build.sh` plus the pinned tarball. s7b remains a candidate only.

The executable contract is `docs/addenda/i010-web-wasm-shaping-v1.md`. Original planning snapshots and the C.5 addendum are not rewritten.

## Consequences

I-010 stays partial because source-interval crop and MP4/preview burn-in stay closed, color-font tables are detected but not drawn, lossless ASS effects are not claimed, a headed browser / real-device / hardware-GPU profile is not claimed, and hard dependency I-005 stays partial. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. Frozen Increment C.5 / C.4 / 2.94 / 2.95 evidence hashes are not rewritten.

## Evidence

`docs/implementation/evidence/i010-web-wasm-shaping/`.

## Follow-up

Do not mark I-010 complete. Do not open source-interval crop, MP4/preview burn-in, or I-004 attach. Do not rewrite Increment 2.94 / 2.95 / C.4 / C.5 admissions. A later slice may add color-font drawing, a headed-browser admission, or a hardware-GPU profile without inventing new product-line names. I-005 remains a hard dependency.
