# ADR 0434 — Vector masks, boolean stacks, and tracked mask planner

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 13.02 / @美术设计

## Context

Phase 13 needed a Web-safe vector-mask model for rectangle, ellipse, and
closed cubic-Bezier shapes, boolean stacking, and deterministic follow
of a subject track — without importing `dart:io` into
`packages/studio_motion_fx`, and without claiming a GPU rasterizer or a
general-purpose AI matte.

## Decision

1. **`VectorMaskShape`** covers `rectangle`, `ellipse`, and a closed
   multi-knot cubic-Bezier path (each segment tessellated at a fixed
   64 samples). Shapes live in the unit frame `[0, 1]`, support
   `feather`, `expansion`, `opacity`, and `invert`, and expose
   `containsPoint` / `sampleAlpha` via signed distance plus a
   smoothstep feather (edge coverage is `0.5 * opacity` when
   `feather > 0`). Geometry and reported bounds are clamped into the
   unit frame. Canonical JSON round-trips are provided.
2. **`MaskBooleanOp`** (`add` / `subtract` / `intersect`) and
   **`VectorMaskStack`** evaluate layers in order onto an accumulator
   that starts at 0, skip disabled layers, and report coverage plus a
   conservative effective bounding box. The stack is immutable and
   round-trips through canonical JSON.
3. **`TrackedMaskPlanner`** binds a shape or stack to
   `MaskTrackKeyframe` samples (also constructible from
   `MotionTrackPath` / `VisionTrackResult`). It interpolates
   translation, scale, and rotation piecewise-linearly between
   available keyframes, holds endpoints outside the range, never
   invents unavailable samples, and clamps the followed geometry back
   into the unit frame. The evaluated snapshot and the planner itself
   have canonical JSON round-trips.

## Consequences

- `packages/studio_motion_fx/lib/` stays zero `dart:io`.
- Coverage is a deterministic CPU reference contract, not a GPU
  compositing backend. The engine is not yet wired into the default
  workbench chrome.
