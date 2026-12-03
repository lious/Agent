# ADR 0444 — Film grain, halation / bloom, lens vignette, and optical look pipeline

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 15.02 / @美术设计

## Context

Phase 15 needed a Web-safe optical-look engine for film grain, red-
orange halation and highlight bloom, lens vignette / chromatic
aberration / radial distortion, and a small catalog of original
parametric stock-look presets. The work must not import `dart:io`
into `packages/studio_color_hdr`, must not use Dart2JS-unsafe
int64-max sentinels (the grain sampler is a 31-bit-safe seed in
`0 ..= 2^31-1`), and must not claim a measured camera-negative scan,
a vendor plug-in, or a GPU compositor.

## Decision

1. **`FilmGrainSpec`** is a deterministic 32-bit-safe value-noise
   grain field. Intensity and chroma ratio live in `[0, 1]`; shadow /
   midtone / highlight responses live in `[0, 2]`. **`FilmGauge`**
   (`mm8` / `mm16` / `mm35` / `mm65`) produces a strictly monotone
   physical scale (8 mm coarsest, 65 mm finest). Identical seeds
   reproduce; intensity `0` is a zero delta.
2. **`HalationBloomSpec`** models a red-orange halation (threshold,
   radius, color shift in `[-1, 1]` from deep red to amber) plus a
   highlight bloom (strength, threshold, radius). Below threshold the
   residual is zero.
3. **`LensVignetteChromaticSpec`** covers vignette strength in
   `[-1, 1]` (positive darkens corners, negative lifts them), midpoint,
   roundness, and feather; radial chromatic R/B offsets; and `k1` /
   `k2` radial distortion. Helper mappings expose deterministic UVs
   for shaders.
4. **`FilmStockLookPreset`** ships five original parametric bilingual
   looks with stable ids: `kodak_2383_print` (柯达 2383 印片风格),
   `fuji_eterna_250d` (富士 Eterna 250D 风格), `vintage_16mm_warm`
   (复古 16mm 暖调风格), `monochrome_noir_400` (黑白黑色电影 400 风格),
   and `anamorphic_neon_bloom` (变形宽银幕霓虹光晕风格). Names are
   explicitly parameterized simulations, not licensed stock scans.
5. **`OpticalLookPipeline`** composes the stages, compiles a
   lexicographically ordered uniform dictionary, and evaluates a
   deterministic per-pixel / luminance reference in `[0, 1]`. Specs
   and pipelines have byte-stable canonical JSON round-trips.

## Consequences

- `packages/studio_color_hdr/lib/` stays zero `dart:io`. New optical
  sources contain no `0x7fff…` int64-max or `1 << 63` literals.
- This is a deterministic CPU reference contract and shader-uniform
  compiler, not a measured film scan and not a DaVinci / Resolve
  plug-in clone. The engine is not yet wired into the default
  workbench chrome (reserved for Increment 15.05).
