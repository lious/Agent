# ADR 0459 — Video stabilization trajectory and crop-budget planner

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 18.03

## Context

Phase 18 targets editing efficiency and delivery quality. Handheld or
action footage needs a deterministic planner that smooths a camera
motion trajectory, reports how much high-frequency jitter is removed,
and tells the operator when the required zoom would exceed a crop
budget. The work belongs in `packages/studio_motion_fx`, stays
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals), and must not claim a reserved ADR number in the
originating clone or touch the default workbench (reserved for a
later assembly increment).

## Decision

1. **`StabilizationProfile`** exposes four bilingual built-in presets
   via `builtInPresets` / `forKind`:

   - `handheld_natural` (手持自然防抖) — 1.10× crop, radius 8,
     `auto_zoom`
   - `gimbal_smooth` (云台电影级顺滑) — 1.18× crop, radius 16,
     `auto_zoom`
   - `locked_tripod` (固定三脚架锁定) — 1.25× crop, radius 30,
     `clamp_crop`
   - `action_fast` (运动快切防抖) — 1.05× crop, radius 4,
     `reflect_edge`

   Each profile selects a filter (`gaussian` or `movingAverage`), an
   optional rolling-shutter compensation flag, and a border-fill
   strategy (`auto_zoom` / `reflect_edge` / `clamp_crop`). Invalid
   radii, non-finite weights, or unknown kind ids are rejected with
   stable `StabilizationException` codes.

2. **`StabilizationTrajectoryPlanner`** takes a non-empty,
   strictly increasing sequence of `CameraMotionFrameSample` rows
   (`dx`, `dy`, `rotationDeg`, `scale`). It integrates the path,
   applies a reflected-index padded Gaussian or moving-average
   window, and converts the residual into per-frame
   `StabilizedFrameTransform` values. Compensation is clamped to the
   profile crop budget by a 48-step bisection. Rolling-shutter skew
   is emitted only when the profile enables it. The planner is a
   pure function: it folds `-0.0`, uses no clock or RNG, and
   rejects empty, non-monotonic, or non-finite trajectories.

3. **`StabilizationPlanReport`** records second-order-difference
   jitter RMS before and after smoothing, the percent reduction
   (honestly `0.0` on a still path), the unclamped `requiredMinZoom`,
   the applied global zoom (always `<= maxCropScale`), a
   frame-sorted list of crop-budget overflow alerts, and a smoothness
   trade-off curve sampled at default budgets `1.02×`…`1.30×`
   (larger budgets relax clamps and never reduce the jitter gain).
   Profiles, per-frame transforms, and reports round-trip through
   lexicographic canonical JSON (`version: 1`) with byte-identical
   encodings for identical inputs. This is a planner; it does not
   warp pixels or spawn FFmpeg.

## Consequences

- `packages/studio_motion_fx/lib/` stays zero `dart:io`. New
  `lib/src/stabilization/` sources and
  `test/video_stabilization_planner_test.dart` contain no `0x7fff…`
  or `1 << 63` literals. The only `studio_motion_fx.dart` change is
  one appended `export 'src/stabilization/stabilization.dart';`.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p18-stabilization` @
  `5401f9a3f06accdd96589d4269594b6dadf4d0c5` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_motion_fx`: 0 issues
  - `dart test packages/studio_motion_fx`: **209/209** (existing 198
    + 11 new `video_stabilization_planner_test.dart` cases)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_motion_fx/lib/src/stabilization/` and
    `packages/studio_motion_fx/test/video_stabilization_planner_test.dart`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. Both source clones were left untouched.
