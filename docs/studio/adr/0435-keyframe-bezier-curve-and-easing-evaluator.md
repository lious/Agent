# ADR 0435 — Keyframe cubic Bezier curve and easing evaluator

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 13.03 / @跨端

## Context

Phase 13 needed a Web-safe, deterministic keyframe curve engine for
multi-property animation — cubic-Bezier easing, value and speed-curve
sampling, and time-range scaling — without importing `dart:io` into
`packages/studio_nle_ops`, and without rewriting the frozen inverse-ops
path.

## Decision

1. **`KeyframeHandle`** stores a unit-time handle `(x, y)`. `x` is
   clamped to `[0, 1]`; `y` may overshoot. `NaN` / `Infinity` are
   rejected. A `strict` constructor refuses out-of-range `x` instead of
   clamping. **`KeyframeEasingPreset`** covers `linear`, `hold`,
   `easeIn`, `easeOut`, `easeInOut`, `overshoot`, and
   `customCubicBezier`, with stable wire keys.
2. **`CubicBezierSolver`** is a monotonic cubic solver (Newton-Raphson
   with bisection fallback). It never divides by zero and stays
   accurate to ≤ 1e-7 on finite unit inputs, including pathological
   handles. **`KeyframeCurveEvaluator`** samples value and speed
   curves and evaluates one or many tracks into a
   `KeyframeEvaluationSnapshot`.
3. **`KeyframeCurveTrack`** / **`KeyframeTrackSet`** are immutable,
   strictly time-ordered (unique ids and times). Edits (add / remove /
   move) return a new track. `scaleTimeRange` defaults to `reject` on
   collisions and optionally packs colliding keys 1 µs apart. Tracks,
   snapshots, and sample sheets have canonical JSON round-trips.

## Consequences

- `packages/studio_nle_ops/lib/` stays zero `dart:io`.
- This is an evaluation engine. It does not replace the existing NLE
  inverse-ops command path, and it is not yet wired into the default
  workbench chrome.
