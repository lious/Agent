# ADR 0438 — HSL qualifier, Power Windows, and secondary grade node

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 14.02 / @美术设计

## Context

Phase 14 needed a Web-safe secondary-color engine for local HSL
qualification, Power Windows, and a combined grade node — without
importing `dart:io` into `packages/studio_color_hdr`, without rewriting
the existing Increment 4.85 `hsl_secondary` path, and without claiming
AI subject detection or vendor-plugin compatibility.

## Decision

1. **`HslQualifierSpec`** is a rule-based keyer that emits a `[0, 1]`
   mask alpha. Hue uses the shortest circular distance on a `0–360°`
   wheel (windows wrap across the `0°/360°` boundary). Saturation and
   luma are linear gates on `[0, 1]`. Disabled channels contribute `1`.
   The three soft gates are multiplied, then remapped by `cleanBlack` /
   `cleanWhite` (strictly `0 ≤ cleanBlack < cleanWhite ≤ 1`), then
   optionally inverted. Canonical JSON round-trips are provided.
2. **`PowerWindowSpec`** covers `circle` (ellipse via `aspectRatio` =
   width/height, default `1`), `linearGradient`, and `polygon`
   (at least three vertices). Windows live in the unit frame, support
   feather, aspect, counterclockwise rotation in degrees, and `invert`,
   and expose a deterministic `evaluatePoint` alpha in `[0, 1]`.
   Invalid non-finite points, non-positive radius/aspect, negative
   feather, or undersized polygons throw `POWER_WINDOW_INVALID`.
   Canonical JSON round-trips cover all three types.
3. **`SecondaryColorGradeNode`** combines an optional HSL qualifier
   with an optional Power Window via `QualifierCombineMode`: `and`
   multiplies soft mattes, `or` takes the max, and `subtract` clamps
   `hslAlpha - windowAlpha` into `[0, 1]`. A single provided mask is
   used directly; neither yields `1`. **`SecondaryGradeAdjustment`**
   applies local Hue / Sat / Luma / Temperature / Tint (with a `[0, 1]`
   mix) only inside the selection; pixels outside the mask stay
   strictly unchanged, and extreme grades clamp into the legal `[0, 1]`
   gamut. The node, its evaluation, and the adjustment have canonical
   JSON round-trips. Local error codes stay in `qualifier_codes.dart`.

## Consequences

- `packages/studio_color_hdr/lib/` stays zero `dart:io`.
- This is a deterministic CPU reference contract, not a GPU renderer
  and not a DaVinci / Baselight plugin clone. The engine is not yet
  wired into the default workbench chrome.
