# ADR C.4 — Official I-010 shared text-shaping and glyph path

## Status

Accepted for captions-side Increment C.4 as the shared text-shaping / glyph-run path that s4 / s6 still left closed after Increment 2.94 and Increment 2.95. This identifier continues the I-010 C.x series (C.1 ASS font policy, C.2 declared script coverage, C.3 official sidecar acceptance) and does not occupy a published mainline 2.xx number. Increment 2.94 CaptionSafeAreaAdmission and Increment 2.95 SystemFontLineBreakAdmission remain DEV-PURE admissions only; their frozen tests and evidence hashes are not rewritten. I-005 and I-010 remain partial. This increment does not mark I-010 complete, does not claim deterministic OpenType shaping or bidirectional layout, and does not claim lossless roundtrip of arbitrary ASS effects. Source-interval crop and MP4/preview text burn-in stay closed. Official InversePatch `kind` stays `restoreSnapshot`. Project `user_version` stays 9. Schema v10 is not merged. No paid API is called. `tools/acceptance/run_task.py` I-010 routing is not changed.

## Context

s4 “textStyle / caption” requires `fontRef/hash`, `fontSizePx`, `fillRGBA`, `strokePx`, `shadow`, `lineHeight`, `letterSpacing`, `alignment`, and canvas-pixel `layoutRect`. It also requires that text shaping first produce glyph runs, that missing glyphs take a licensed fallback and be reported, that captions avoid `safeArea`, and that platforms must not rely on a system default font. s4’s closed RenderNode union gives `TextNode(cueId/glyphRunHash)`. s6 requires preview and export to compile the same semantic graph and forbids assembling `drawtext` at export time; glyph results and font hashes are shared across clients.

Increment 2.94 officialized only the inset reading of `brandPolicy.safeArea` as a layout-box admission. Increment 2.95 officialized only that an explicit `fontRef` or font hash is required and that a platform system-font default is refused. Neither increment shaped text, loaded font bytes, produced glyph runs, or hashed a TextNode. C.1 and C.2 officialize narrower ASS sidecar family-name fallback, not a glyph-run shaper.

Industry roles are kept distinct: font loading and rasterization own Bezier outlines, composite glyphs, and curve flattening; OpenType shaping (substitution, positioning, ligatures, punctuation, bidirectional scripts) is a shaper responsibility, typically HarfBuzz, and is not claimed complete here. Common color-font forms are COLR, bitmap glyphs (sbix / CBDT), and SVG. This increment does not invent product lines named 「三色 / 十色彩」. CPU scanline fill includes even-odd and non-zero winding. GPU SDF / MSDF exists so glyphs stay sharp at arbitrary sizes and is not implemented here as a blur or shadow emitter. FreeType and HarfBuzz are not vendored in this slice (s7b would place them on the SBOM); a future native backend can implement the same glyph-run contract.

## Decision

The official shared entry path is `packages/studio_text_shaper`. Linux and Web tests can exercise the same Dart library. The contract is:

- A `FontRegistry` accepts only explicit `fontRef` / font-byte SHA-256 (`sha256:` + 64 lowercase hex). There is no system-font lookup. A platform system-font default is `SYSTEM_FONT_DEFAULT_FORBIDDEN`. Missing identity is `FONT_REF_REQUIRED`. A supplied hash must match the bytes (`FONT_HASH_MISMATCH`).
- Font loading parses SFNT/TrueType `cmap` (formats 4 and 12), `hmtx`, and `glyf` (simple and composite glyphs). Table presence is reported for `GSUB` / `GPOS` and for color-font forms COLR, sbix, CBDT, and SVG. Those layout and color tables are not executed.
- Shaping maps Unicode clusters to glyph runs with advances scaled by `fontSizePx`, then applies `letterSpacing`, `lineHeight`, `alignment`, and the canvas-pixel `layoutRect` read as `[left, top, right, bottom]`, consistent with the ADR 0193 inset-tuple reading rather than an invented xywh packing. Style fill, stroke, and shadow are carried on the request; they do not change `glyphRunHash`.
- A code point missing from the requested face is looked up only in registry faces marked `licensedForFallback`. A successful substitute is reported. An unlicensed face is not used. If no licensed face covers the cluster, a primary `.notdef` slot is kept, the cluster is not dropped, and an uncovered report is emitted. Coverage is not invented.
- When `safeArea` insets and canvas size are supplied, both the declared layout box and the ink bounds are checked against the inner rectangle `(left, top, 1-right, 1-bottom)`. Violations are `SAFE_AREA_VIOLATION`. This composes the 2.94 inset math and does not rewrite ADR 0193 or its frozen admission tests.
- `glyphRunHash` is `sha256` of a canonical `studio.glyphRun.v1` payload (text, metric style, quantized positions, font hashes, glyph ids). The same inputs therefore share a hash across clients. `TextNode` identity is `cueId` plus `glyphRunHash`. Preview and export attach that same node. Assembling FFmpeg `drawtext` is `FFMPEG_DRAWTEXT_FORBIDDEN`.
- A CPU scanline rasterizer flattens quadratic outlines and fills with even-odd or non-zero winding. This is a glyph-path proof, not a preview or MP4 burn-in, and not a GPU SDF/MSDF implementation.

The shaper is a bounded cmap + metrics implementation. Bidirectional reordering and GSUB/GPOS substitution are reported when relevant (`complexScriptReported`, `openTypeLayoutTablesPresent`) and are not executed. `deterministicShapingClaimed` stays false.

`tools/spikes/shared_text_shaping/README.md` points at this library. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Consequences

I-010 stays partial because source-interval crop and MP4/preview burn-in stay closed, deterministic full OpenType shaping and lossless arbitrary ASS effects are not claimed, and hard dependency I-005 stays partial. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. Frozen Increment 2.94 / 2.95 evidence and C.1–C.3 hashes are not rewritten. No new persistence table. No production algebra, insertion order, `IMPLICIT_GAP`, or InversePatch `kind` change.

## Evidence

`docs/implementation/evidence/i010-shared-text-shaping/`.

## Follow-up

Do not mark I-010 complete. Do not open source-interval crop or MP4/preview burn-in. Do not claim deterministic shaping or lossless ASS effects. Do not rewrite Increment 2.94 / 2.95 admissions. A later slice may attach a licensed FreeType + HarfBuzz backend to this same glyph-run contract, or implement color-font rendering and GPU SDF/MSDF, without inventing new product-line names. I-005 remains a hard dependency.
