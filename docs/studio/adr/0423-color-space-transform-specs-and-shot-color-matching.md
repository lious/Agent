# ADR 0423 — Color-space transform specs and shot color matching

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 11.03 / @美术设计

## Context

Professional grading needed a Web-safe way to declare color-space transforms
and to match a shot to a reference look (lift/gamma/gain/saturation) without
importing `dart:io` into `packages/studio_color_hdr`.

## Decision

1. **`ColorSpaceTransformSpec`** covers Rec.709 / sRGB / Display P3 /
   Rec.2020 HLG / Rec.2020 PQ / Log-to-Rec.709 (Log is explicitly
   `isVendorLut: false`, not a vendor LUT). It flags gamut compression and
   HDR mapping (`gamutCompressionRequired` / `hdrToneMappingRequired` /
   `gamutWarningCode`), performs sample-level legal-gamut checks, and
   round-trips as canonical JSON.
2. **`ShotColorStats` / `ShotColorMatcher`** deterministically solve Lift /
   Gamma / Gain / Saturation from shadow/mid/highlight RGB means and
   standard deviations. `strength ∈ [0, 1]` interpolates monotonically
   (identity when the same shot or `strength == 0`), with divide-by-zero
   guards, `ColorWheelsNode` formulas, and legal-gamut `[0, 1]` clamping
   plus warnings.

## Consequences

- `packages/studio_color_hdr/lib/` stays zero `dart:io`.
- Does not claim a measured display or a vendor camera LUT from this
  increment.
