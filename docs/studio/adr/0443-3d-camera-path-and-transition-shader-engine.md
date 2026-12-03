# ADR 0443 — 3D camera path evaluator, motion-blur shutter, and transition shaders

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 15.03 / @跨端

## Context

Phase 15 needed a Web-safe 3D camera-path planner: rig keyframes,
analytic interpolation, a cinematic shutter used to scale motion blur,
right-handed view / perspective matrix summaries, and a small catalog
of transition-shader presets that compile deterministic uniforms.
The work must not import `dart:io` into `packages/studio_motion_fx`,
must not use Dart2JS-unsafe int64-max sentinels, and must not claim a
GPU renderer, a real-time viewport, or an After Effects / Blender
camera runtime.

## Decision

1. **`CameraRig3DKeyframe`** records a path sample at a non-negative
   `timeMs` with world position, Euler angles (`pitch` / `yaw` /
   `roll`, each in `[-3600, 3600]` with no implicit wrap), `fovDeg` in
   `[5, 170]`, `focusDistance` in `[0.05, 10000]`, and `apertureFStop`
   in `[0.7, 64]`. Out-of-range, `NaN`, and `±Infinity` values are
   rejected; `-0.0` is folded to `0.0`.
2. **`MotionBlurShutterSpec`** stores `shutterAngleDeg ∈ [0, 360]`
   (default 180°), `sampleCount ∈ [1, 64]` (default 8), a positive
   `referenceFps` used only for
   `exposureSeconds = shutterDutyCycle / referenceFps`, and an
   intensity scale. A 0° shutter disables motion blur.
3. **`CameraPathEvaluator`** interpolates a strictly monotonic path
   with `CameraInterpolationMode` `linear`, `easeInOut`, or
   `smoothstep`, evaluates at any `timeMs`, and reports analytic
   linear / angular velocity plus a shutter-scaled motion-blur
   intensity. **`CameraMatrixSummary`** publishes a right-handed
   column-major 4×4 view matrix and a perspective projection
   summary. Evaluations and specs have byte-stable canonical JSON
   round-trips.
4. **`TransitionShaderSpec`** ships six built-in bilingual presets
   with stable wire ids: `whip_pan_blur` (甩镜模糊),
   `zoom_burst_punch` (变焦冲击), `film_burn_leak` (胶片漏光灼烧),
   `glitch_rgb_split` (故障 RGB 分离), `directional_wipe_soft`
   (柔和方向擦除), and `cross_dissolve_filmic` (电影感叠化). At a
   `progress ∈ [0, 1]` it compiles a deterministic uniform map and a
   motion-blur weight.

## Consequences

- `packages/studio_motion_fx/lib/` stays zero `dart:io`. New camera
  sources contain no `0x7fff…` or `1 << 63` literals.
- This is a deterministic CPU planner, not a GPU compositor or a
  third-party camera host. The engine is not yet wired into the
  default workbench chrome (reserved for Increment 15.05).
